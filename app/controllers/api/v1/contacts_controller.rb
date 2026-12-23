module Api
  module V1
    class ContactsController < ApplicationController
      UUID_REGEX = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i

      # GET /api/v1/contacts
      def index
        contacts = current_user.contacts
          .includes(:contact_user)
          .order(Arel.sql("COALESCE(last_message_timestamp, contacts.created_at) DESC"))

        render json: {
          contacts: contacts.map { |c| serialize_contact(c) }
        }, status: :ok
      end

      # POST /api/v1/contacts
      def create
        identifier = (params[:target_user_id] || params[:username] || params[:identifier]).to_s.strip
        target_user = find_user_by_identifier(identifier)

        unless target_user
          return render json: { error: "User '#{identifier}' not found" }, status: :not_found
        end

        if target_user.id == current_user.id
          return render json: { error: "Cannot add yourself as a contact" }, status: :unprocessable_entity
        end

        contact = current_user.contacts.find_or_initialize_by(contact_user_id: target_user.id)
        desired_nickname = params[:nickname].presence || contact.nickname.presence || target_user.nickname.presence || target_user.username || "User #{target_user.id[0..7]}"
        contact.nickname = desired_nickname
        contact.is_air_gapped = ActiveModel::Type::Boolean.new.cast(params[:is_air_gapped]) if params.key?(:is_air_gapped)
        contact.last_message_preview = params[:last_message_preview] if params.key?(:last_message_preview)
        contact.last_message_timestamp ||= Time.current

        if contact.save
          render json: { contact: serialize_contact(contact) }, status: :ok
        else
          render json: { errors: contact.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/contacts/:id
      def update
        contact = current_user.contacts.find_by(contact_user_id: params[:id])
        unless contact
          return render json: { error: "Contact not found" }, status: :not_found
        end

        updates = {}
        updates[:nickname] = params[:nickname].strip if params[:nickname].present?
        updates[:is_air_gapped] = ActiveModel::Type::Boolean.new.cast(params[:is_air_gapped]) if params.key?(:is_air_gapped)
        updates[:is_blocked] = ActiveModel::Type::Boolean.new.cast(params[:is_blocked]) if params.key?(:is_blocked)
        updates[:last_message_preview] = params[:last_message_preview] if params.key?(:last_message_preview)
        if params[:last_message_timestamp].present?
          updates[:last_message_timestamp] = Time.iso8601(params[:last_message_timestamp]) rescue Time.current
        end

        if contact.update(updates)
          render json: { contact: serialize_contact(contact) }, status: :ok
        else
          render json: { errors: contact.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/contacts/:id
      def destroy
        contact = current_user.contacts.find_by(contact_user_id: params[:id])
        contact&.destroy
        render json: { status: "deleted" }, status: :ok
      end

      private

      def find_user_by_identifier(identifier)
        return nil if identifier.blank?

        if identifier.match?(UUID_REGEX)
          User.find_by(id: identifier)
        else
          clean = identifier.downcase.sub(/^@/, "")
          User.where("LOWER(username) = ?", clean).first || User.find_by(public_identity_key: identifier)
        end
      end

      def serialize_contact(contact)
        peer = contact.contact_user
        {
          id: peer.id,
          public_identity_key: peer.public_identity_key,
          nickname: contact.nickname.presence || peer.nickname.presence || peer.username || "User",
          username: peer.username,
          avatar_url: peer.avatar_url,
          is_air_gapped: contact.is_air_gapped,
          is_blocked: contact.is_blocked,
          created_at: contact.created_at.iso8601,
          last_message_preview: contact.last_message_preview,
          last_message_timestamp: contact.last_message_timestamp&.iso8601,
          online: PresenceService.online?(peer.id)
        }
      end
    end
  end
end
