module Api
  module V1
    class GroupsController < ApplicationController
      before_action :set_group, only: [:show, :update, :accept, :reject, :invite, :update_role, :remove_member]
      before_action :require_group_admin!, only: [:update, :invite, :update_role]

      # GET /api/v1/groups
      def index
        memberships = current_user.group_memberships
          .includes(invited_by: [], group: [:creator, { group_memberships: :user }, :chat_messages])
          .where(status: %w[active invited])

        active_groups = []
        invitations = []

        memberships.each do |membership|
          group = membership.group
          if membership.status == "active"
            active_groups << serialize_group(group, membership)
          elsif membership.status == "invited"
            invitations << serialize_invitation(group, membership)
          end
        end

        render json: {
          groups: active_groups,
          invitations: invitations
        }, status: :ok
      end

      # POST /api/v1/groups
      def create
        name = params[:name].to_s.strip
        if name.blank?
          return render json: { error: "Group name is required" }, status: :unprocessable_entity
        end

        member_ids = Array(params[:member_ids]).map(&:to_s).reject(&:blank?).uniq

        group = nil
        ActiveRecord::Base.transaction do
          group = Group.create!(
            name: name,
            description: params[:description].to_s.strip.presence,
            avatar_url: params[:avatar_url].presence,
            creator: current_user
          )

          # Creator is active admin
          creator_membership = group.group_memberships.create!(
            user: current_user,
            role: "admin",
            status: "active",
            invited_by: current_user
          )

          # Invite selected users
          invited_memberships = []
          member_ids.each do |uid|
            next if uid == current_user.id

            target = User.find_by(id: uid) || User.where("LOWER(username) = ?", uid.downcase.sub(/^@/, "")).first
            next unless target

            m = group.group_memberships.find_or_initialize_by(user_id: target.id)
            m.role = "member"
            m.status = "invited"
            m.invited_by = current_user
            m.save!
            invited_memberships << m
          end

          invited_memberships.each do |m|
            broadcast_invitation(group, m)
          end

          render json: { group: serialize_group(group, creator_membership) }, status: :created
        end
      rescue ActiveRecord::RecordInvalid => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      # GET /api/v1/groups/:id
      def show
        membership = @group.group_memberships.find_by(user_id: current_user.id)
        unless membership && %w[active invited].include?(membership.status)
          return render json: { error: "Not authorized to view this group" }, status: :forbidden
        end

        render json: {
          group: serialize_group(@group, membership),
          members: @group.group_memberships.includes(:user).where.not(status: "rejected").map { |m| serialize_member(m) }
        }, status: :ok
      end

      # PATCH /api/v1/groups/:id (Admin only)
      def update
        updates = {}
        updates[:name] = params[:name].strip if params[:name].present?
        updates[:description] = params[:description].to_s.strip if params.key?(:description)
        updates[:avatar_url] = params[:avatar_url] if params.key?(:avatar_url)

        if @group.update(updates)
          broadcast_group_update(@group)
          membership = @group.group_memberships.find_by(user_id: current_user.id)
          render json: { group: serialize_group(@group, membership) }, status: :ok
        else
          render json: { errors: @group.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # POST /api/v1/groups/:id/accept
      def accept
        membership = @group.group_memberships.find_by(user_id: current_user.id)
        unless membership
          return render json: { error: "Invitation not found" }, status: :not_found
        end

        membership.update!(status: "active")
        create_system_message!(@group, "#{current_user.nickname || current_user.username || 'A member'} joined the group")
        broadcast_group_update(@group)

        render json: { group: serialize_group(@group, membership) }, status: :ok
      end

      # POST /api/v1/groups/:id/reject
      def reject
        membership = @group.group_memberships.find_by(user_id: current_user.id)
        unless membership
          return render json: { error: "Invitation not found" }, status: :not_found
        end

        membership.update!(status: "rejected")
        broadcast_group_update(@group)

        render json: { status: "rejected", group_id: @group.id }, status: :ok
      end

      # POST /api/v1/groups/:id/invite (Admin only)
      def invite
        user_ids = Array(params[:user_ids] || params[:user_id]).map(&:to_s).reject(&:blank?).uniq
        invited = []

        user_ids.each do |uid|
          target = User.find_by(id: uid) || User.where("LOWER(username) = ?", uid.downcase.sub(/^@/, "")).first
          next unless target

          m = @group.group_memberships.find_or_initialize_by(user_id: target.id)
          next if m.persisted? && m.status == "active"

          m.role ||= "member"
          m.status = "invited"
          m.invited_by = current_user
          m.save!
          invited << m
          broadcast_invitation(@group, m)
        end

        broadcast_group_update(@group)
        render json: { invited_count: invited.size }, status: :ok
      end

      # PATCH /api/v1/groups/:id/members/:user_id/role (Admin only)
      def update_role
        target_membership = @group.group_memberships.find_by(user_id: params[:user_id])
        unless target_membership
          return render json: { error: "Member not found" }, status: :not_found
        end

        new_role = params[:role].to_s
        unless GroupMembership::ROLES.include?(new_role)
          return render json: { error: "Invalid role" }, status: :unprocessable_entity
        end

        if target_membership.role == "admin" && new_role != "admin"
          other_admins = @group.active_memberships.where(role: "admin").where.not(user_id: target_membership.user_id).count
          if other_admins.zero?
            return render json: { error: "Group must have at least one admin" }, status: :unprocessable_entity
          end
        end

        target_membership.update!(role: new_role)
        broadcast_group_update(@group)
        render json: { member: serialize_member(target_membership) }, status: :ok
      end

      # DELETE /api/v1/groups/:id/members/:user_id (Admin removes member OR user leaves)
      def remove_member
        target_user_id = params[:user_id]
        is_self = (target_user_id == current_user.id)

        unless is_self || @group.admin?(current_user)
          return render json: { error: "Only group admins can remove other members" }, status: :forbidden
        end

        target_membership = @group.group_memberships.find_by(user_id: target_user_id)
        unless target_membership
          return render json: { error: "Member not found" }, status: :not_found
        end

        user_label = target_membership.user&.nickname || target_membership.user&.username || "A member"
        was_admin = target_membership.role == "admin"
        target_membership.destroy!

        remaining_active = @group.active_memberships.order(:created_at)
        if remaining_active.empty?
          @group.destroy!
          return render json: { status: "group_deleted" }, status: :ok
        end

        if was_admin && remaining_active.where(role: "admin").none?
          remaining_active.first.update!(role: "admin")
        end

        action_text = is_self ? "#{user_label} left the group" : "#{user_label} was removed from the group"
        create_system_message!(@group, action_text)
        broadcast_group_update(@group)

        render json: { status: "removed" }, status: :ok
      end

      private

      def set_group
        @group = Group.find_by(id: params[:id])
        render json: { error: "Group not found" }, status: :not_found unless @group
      end

      def require_group_admin!
        unless @group.admin?(current_user)
          render json: { error: "Admin access required for this action" }, status: :forbidden
        end
      end

      def create_system_message!(group, text)
        token = "sys_#{SecureRandom.uuid}"
        envelope = {
          senderId: current_user.id,
          groupId: group.id,
          type: "system",
          content: text,
          timestamp: Time.current.iso8601
        }.to_json

        msg = ChatMessage.create!(
          sender: current_user,
          group: group,
          ephemeral_delivery_token: token,
          encrypted_payload: envelope,
          status: "sent"
        )

        group.active_memberships.find_each do |membership|
          ActionCable.server.broadcast("chat_user_#{membership.user_id}", {
            type: "incoming_message",
            delivery_token: token,
            payload: envelope,
            group_id: group.id,
            sender_id: current_user.id,
            sender_nickname: current_user.nickname || current_user.username,
            timestamp: msg.created_at.iso8601
          })
        end
      end

      def broadcast_invitation(group, membership)
        ActionCable.server.broadcast("chat_user_#{membership.user_id}", {
          type: "group_invitation",
          invitation: serialize_invitation(group, membership)
        })
      rescue => e
        Rails.logger.warn("[GroupsController] Broadcast invitation failed: #{e.message}")
      end

      def broadcast_group_update(group)
        group.group_memberships.where(status: %w[active invited]).find_each do |m|
          ActionCable.server.broadcast("chat_user_#{m.user_id}", {
            type: "group_updated",
            group_id: group.id
          })
        end
      rescue => e
        Rails.logger.warn("[GroupsController] Broadcast update failed: #{e.message}")
      end

      def serialize_member(m)
        u = m.user
        {
          user_id: u.id,
          username: u.username,
          nickname: u.nickname.presence || u.username || "User",
          avatar_url: u.avatar_url,
          role: m.role,
          status: m.status,
          online: PresenceService.online?(u.id)
        }
      end

      def serialize_group(group, caller_membership)
        active_count = group.group_memberships.count { |m| m.status == "active" }
        last_msg = group.chat_messages.max_by(&:created_at)
        last_preview = nil
        if last_msg
          parsed = JSON.parse(last_msg.encrypted_payload) rescue nil
          last_preview = if parsed.is_a?(Hash)
                           case parsed["type"]
                           when "image" then "📷 Photo"
                           when "video" then "🎥 Video"
                           when "sticker" then "✨ Sticker"
                           else parsed["content"].to_s
                           end
                         else
                           last_msg.encrypted_payload
                         end
        end

        {
          id: group.id,
          name: group.name,
          description: group.description,
          avatar_url: group.avatar_url,
          creator_id: group.creator_id,
          my_role: caller_membership&.role || "member",
          my_status: caller_membership&.status || "active",
          member_count: active_count,
          last_message_preview: last_preview,
          last_message_timestamp: (last_msg&.created_at || group.updated_at).iso8601,
          created_at: group.created_at.iso8601
        }
      end

      def serialize_invitation(group, membership)
        inviter = membership.invited_by
        {
          group_id: group.id,
          group_name: group.name,
          description: group.description,
          avatar_url: group.avatar_url,
          invited_by_id: inviter&.id,
          invited_by_name: inviter&.nickname.presence || inviter&.username || "Someone",
          member_count: group.group_memberships.count { |m| m.status == "active" },
          created_at: membership.created_at.iso8601
        }
      end
    end
  end
end
