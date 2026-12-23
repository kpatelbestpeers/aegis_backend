class SealedSenderRouter
  UUID_REGEX = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i

  # Relays a payload to a DM recipient or an entire active Group, persisting history for non-receipt messages
  def self.route(recipient_id: nil, group_id: nil, sender: nil, encrypted_payload:, ephemeral_delivery_token:)
    parsed = parse_payload(encrypted_payload)
    resolved_sender = sender || User.find_by(id: parsed&.dig("senderId"))
    resolved_group_id = group_id.presence || parsed&.dig("groupId").presence

    # 1. Handle delivery / read receipt envelopes without creating chat history
    if parsed && parsed["envelopeType"] == "receipt"
      return route_receipt(
        recipient_id: recipient_id,
        encrypted_payload: encrypted_payload,
        ephemeral_delivery_token: ephemeral_delivery_token,
        parsed: parsed
      )
    end

    # 2. Group message routing
    if resolved_group_id.present?
      return route_group_message(
        group_id: resolved_group_id,
        sender: resolved_sender,
        encrypted_payload: encrypted_payload,
        ephemeral_delivery_token: ephemeral_delivery_token
      )
    end

    # 3. Direct 1-to-1 message routing
    cleaned_id = recipient_id.to_s.strip
    recipient = find_recipient(cleaned_id)
    unless recipient
      Rails.logger.warn("[SealedSenderRouter] Recipient not found for identifier: '#{cleaned_id}'")
      return { success: false, error: "Recipient '#{cleaned_id}' not found" }
    end

    if recipient.throttled?
      return { success: false, error: "Recipient is currently throttled" }
    end

    # Deduplicate if client sends via both ActionCable WS and REST fallback
    if ChatMessage.exists?(ephemeral_delivery_token: ephemeral_delivery_token)
      return { success: true, delivery_token: ephemeral_delivery_token, deduplicated: true }
    end

    created_at = Time.current
    if resolved_sender.present?
      msg = ChatMessage.create!(
        sender: resolved_sender,
        recipient: recipient,
        encrypted_payload: encrypted_payload,
        ephemeral_delivery_token: ephemeral_delivery_token,
        status: "sent"
      )
      created_at = msg.created_at
    end

    payload_data = {
      type: "incoming_message",
      delivery_token: ephemeral_delivery_token,
      payload: encrypted_payload,
      sender_id: resolved_sender&.id,
      sender_nickname: resolved_sender&.nickname || resolved_sender&.username,
      timestamp: created_at.iso8601
    }

    ActionCable.server.broadcast("chat_user_#{recipient.id}", payload_data)

    undelivered = UndeliveredMessage.create!(
      recipient: recipient,
      encrypted_payload: encrypted_payload,
      ephemeral_delivery_token: ephemeral_delivery_token
    )

    { success: true, message_id: undelivered.id, delivery_token: ephemeral_delivery_token }
  rescue => e
    Rails.logger.error("[SealedSenderRouter] Error routing payload: #{e.message}\n#{e.backtrace.first(5).join("\n")}")
    { success: false, error: e.message }
  end

  def self.route_group_message(group_id:, sender:, encrypted_payload:, ephemeral_delivery_token:)
    group = Group.find_by(id: group_id)
    return { success: false, error: "Group not found" } unless group
    return { success: false, error: "Sender is required for group messages" } unless sender
    return { success: false, error: "You are not an active member of this group" } unless group.active_member?(sender)

    if ChatMessage.exists?(ephemeral_delivery_token: ephemeral_delivery_token)
      return { success: true, delivery_token: ephemeral_delivery_token, deduplicated: true }
    end

    msg = ChatMessage.create!(
      sender: sender,
      group: group,
      encrypted_payload: encrypted_payload,
      ephemeral_delivery_token: ephemeral_delivery_token,
      status: "sent"
    )

    payload_data = {
      type: "incoming_message",
      delivery_token: ephemeral_delivery_token,
      payload: encrypted_payload,
      group_id: group.id,
      sender_id: sender.id,
      sender_nickname: sender.nickname || sender.username,
      timestamp: msg.created_at.iso8601
    }

    group.active_memberships.where.not(user_id: sender.id).find_each do |membership|
      ActionCable.server.broadcast("chat_user_#{membership.user_id}", payload_data)
      UndeliveredMessage.create!(
        recipient_id: membership.user_id,
        encrypted_payload: encrypted_payload,
        ephemeral_delivery_token: ephemeral_delivery_token
      )
    end

    { success: true, message_id: msg.id, delivery_token: ephemeral_delivery_token }
  end

  def self.route_receipt(recipient_id:, encrypted_payload:, ephemeral_delivery_token:, parsed:)
    tokens = Array(parsed["deliveryTokens"]).map(&:to_s).reject(&:blank?)
    single_token = parsed["deliveryToken"].to_s
    tokens << single_token if single_token.present?
    status = parsed["status"].to_s == "read" ? "read" : "delivered"

    ChatMessage.upgrade_status_for_tokens!(tokens.uniq, status) if tokens.any?

    recipient = find_recipient(recipient_id.to_s.strip)
    return { success: false, error: "Receipt recipient not found" } unless recipient

    if UndeliveredMessage.exists?(recipient_id: recipient.id, ephemeral_delivery_token: ephemeral_delivery_token)
      return { success: true, delivery_token: ephemeral_delivery_token, deduplicated: true }
    end

    ActionCable.server.broadcast("chat_user_#{recipient.id}", {
      type: "incoming_message",
      delivery_token: ephemeral_delivery_token,
      payload: encrypted_payload,
      timestamp: Time.current.iso8601
    })

    UndeliveredMessage.create!(
      recipient: recipient,
      encrypted_payload: encrypted_payload,
      ephemeral_delivery_token: ephemeral_delivery_token
    )

    { success: true, delivery_token: ephemeral_delivery_token }
  end

  # Purge delivered message from recipient's pending queue immediately on ACK
  def self.acknowledge_delivery(delivery_token, user: nil)
    if user.present?
      deleted_count = user.undelivered_messages.where(ephemeral_delivery_token: delivery_token).delete_all
    else
      deleted_count = UndeliveredMessage.purge_for_token!(delivery_token)
    end
    deleted_count > 0
  end

  private

  def self.parse_payload(raw)
    return nil if raw.blank?

    parsed = JSON.parse(raw)
    parsed.is_a?(Hash) ? parsed : nil
  rescue JSON::ParserError
    nil
  end

  def self.find_recipient(identifier)
    return nil if identifier.blank?

    if identifier.match?(UUID_REGEX)
      User.find_by(id: identifier)
    else
      User.find_by(public_identity_key: identifier)
    end
  rescue ActiveRecord::StatementInvalid
    nil
  end
end
