class ChatChannel < ApplicationCable::Channel
  def subscribed
    stream_from "chat_user_#{current_user.id}"
    stream_from "presence_updates"

    @connection_token = SecureRandom.hex(8)
    PresenceService.mark_online(current_user.id, @connection_token)

    # On connect, flush any undelivered messages to this user
    flush_undelivered_messages
  end

  def unsubscribed
    PresenceService.mark_offline(current_user.id, @connection_token)
    stop_all_streams
  end

  # Keep presence alive while the WebSocket is active
  def heartbeat(_data = {})
    PresenceService.mark_online(current_user.id, @connection_token || "default")
  end

  # Explicit offline transition before socket closes
  def go_offline(_data = {})
    PresenceService.mark_offline(current_user.id)
  end

  # Client sends an encrypted payload to a recipient or group
  def send_payload(data)
    recipient_id = data["recipient_id"]
    group_id = data["group_id"]
    encrypted_payload = data["encrypted_payload"]
    ephemeral_delivery_token = data["ephemeral_delivery_token"] || SecureRandom.hex(16)

    result = SealedSenderRouter.route(
      recipient_id: recipient_id,
      group_id: group_id,
      sender: current_user,
      encrypted_payload: encrypted_payload,
      ephemeral_delivery_token: ephemeral_delivery_token
    )

    transmit({
      type: "send_receipt",
      delivery_token: ephemeral_delivery_token,
      success: result[:success],
      error: result[:error]
    })
  end

  # Recipient client acknowledges receipt -> purge immediately from undelivered queue
  def acknowledge(data)
    delivery_token = data["delivery_token"]
    if delivery_token.present?
      SealedSenderRouter.acknowledge_delivery(delivery_token, user: current_user)
      transmit({ type: "ack_confirmed", delivery_token: delivery_token })
    end
  end

  # Real-time 1-to-1 or Group Call Ringing & Control Signals
  def call_signal(data)
    signal_type = data["signal_type"]
    room_id = data["room_id"]
    is_video = ActiveModel::Type::Boolean.new.cast(data["is_video"])
    target_user_id = data["target_user_id"]
    group_id = data["group_id"]

    payload = {
      type: "call_signal",
      signal_type: signal_type,
      room_id: room_id,
      is_video: is_video,
      caller_id: current_user.id,
      caller_name: current_user.nickname.presence || current_user.username || "User",
      caller_avatar: current_user.avatar_url,
      group_id: group_id,
      timestamp: Time.current.iso8601
    }

    if group_id.present?
      group = Group.find_by(id: group_id)
      return unless group&.active_member?(current_user)

      group.active_memberships.where.not(user_id: current_user.id).find_each do |m|
        ActionCable.server.broadcast("chat_user_#{m.user_id}", payload)
      end
    elsif target_user_id.present?
      ActionCable.server.broadcast("chat_user_#{target_user_id}", payload)
    end
  end

  private

  def flush_undelivered_messages
    messages = current_user.undelivered_messages.order(created_at: :asc)
    messages.find_each do |msg|
      transmit({
        type: "incoming_message",
        delivery_token: msg.ephemeral_delivery_token,
        payload: msg.encrypted_payload,
        timestamp: msg.created_at.iso8601
      })
    end
  end
end
