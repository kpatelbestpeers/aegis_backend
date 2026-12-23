module Api
  module V1
    class MessagesController < ApplicationController
      # POST /api/v1/messages/send
      def create
        recipient_id = params[:recipient_id]
        group_id = params[:group_id]
        encrypted_payload = params[:encrypted_payload]
        ephemeral_delivery_token = params[:ephemeral_delivery_token] || SecureRandom.hex(16)

        result = SealedSenderRouter.route(
          recipient_id: recipient_id,
          group_id: group_id,
          sender: current_user,
          encrypted_payload: encrypted_payload,
          ephemeral_delivery_token: ephemeral_delivery_token
        )

        if result[:success]
          render json: { status: "sent", delivery_token: ephemeral_delivery_token }, status: :ok
        else
          render json: { error: result[:error] }, status: :unprocessable_entity
        end
      end

      # GET /api/v1/messages/sync
      def sync
        messages = current_user.undelivered_messages.order(created_at: :asc)
        rendered_messages = messages.map do |msg|
          {
            delivery_token: msg.ephemeral_delivery_token,
            payload: msg.encrypted_payload,
            timestamp: msg.created_at.iso8601
          }
        end

        render json: { messages: rendered_messages }, status: :ok
      end

      # GET /api/v1/messages/history?peer_id=<uuid>&since=<iso>&before=<iso>&limit=50
      # OR ?group_id=<uuid>&since=<iso>&before=<iso>&limit=50
      def history
        limit = (params[:limit].presence || 50).to_i.clamp(1, 100)

        scope = if params[:group_id].present?
                  group = Group.find_by(id: params[:group_id])
                  unless group && group.active_member?(current_user)
                    return render json: { error: "Not authorized for this group" }, status: :forbidden
                  end
                  ChatMessage.where(group_id: group.id)
                elsif params[:peer_id].present?
                  peer_id = params[:peer_id]
                  ChatMessage.where(
                    "(sender_id = :me AND recipient_id = :peer) OR (sender_id = :peer AND recipient_id = :me)",
                    me: current_user.id,
                    peer: peer_id
                  )
                else
                  return render json: { error: "peer_id or group_id is required" }, status: :unprocessable_entity
                end

        scope = scope.includes(:sender)

        if params[:before].present?
          cutoff = Time.iso8601(params[:before])
          rows = scope.where("created_at < ?", cutoff).order(created_at: :desc).limit(limit + 1).to_a
          has_more = rows.size > limit
          messages = rows.first(limit).reverse
        else
          since_time = params[:since].present? ? Time.iso8601(params[:since]) : 2.days.ago
          messages = scope.where("created_at >= ?", since_time).order(created_at: :asc).to_a
          has_more = scope.where("created_at < ?", since_time).exists?
        end

        rendered = messages.map do |m|
          {
            id: m.id,
            delivery_token: m.ephemeral_delivery_token,
            sender_id: m.sender_id,
            sender_nickname: m.sender&.nickname || m.sender&.username,
            recipient_id: m.recipient_id,
            group_id: m.group_id,
            payload: m.encrypted_payload,
            status: m.status,
            timestamp: m.created_at.iso8601
          }
        end

        render json: {
          messages: rendered,
          has_more: has_more,
          oldest_timestamp: rendered.first&.dig(:timestamp)
        }, status: :ok
      rescue ArgumentError
        render json: { error: "Invalid timestamp format" }, status: :unprocessable_entity
      end

      # POST /api/v1/messages/ack
      def ack
        delivery_token = params[:delivery_token]
        if delivery_token.present?
          purged = SealedSenderRouter.acknowledge_delivery(delivery_token, user: current_user)
          render json: { status: "acknowledged", purged: purged }, status: :ok
        else
          render json: { error: "Missing delivery_token" }, status: :unprocessable_entity
        end
      end
    end
  end
end
