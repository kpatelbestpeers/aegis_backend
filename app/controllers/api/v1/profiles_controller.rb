module Api
  module V1
    class ProfilesController < ApplicationController
      # GET /api/v1/profile
      def show
        render json: profile_payload(current_user), status: :ok
      end

      # PATCH/PUT /api/v1/profile
      def update
        permitted = params.permit(:nickname, :avatar_url, :email, :phone_number, :mobile_number)
        
        updates = {}
        updates[:nickname] = permitted[:nickname].strip if permitted[:nickname].present?
        updates[:avatar_url] = permitted[:avatar_url] if permitted.key?(:avatar_url)
        updates[:email] = permitted[:email].strip if permitted.key?(:email)
        updates[:phone_number] = (permitted[:phone_number] || permitted[:mobile_number])&.strip if permitted.key?(:phone_number) || permitted.key?(:mobile_number)

        if current_user.update(updates)
          render json: profile_payload(current_user), status: :ok
        else
          render json: { errors: current_user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # GET /api/v1/users/:id/profile
      def public_profile
        target_user = User.find_by(id: params[:id])
        if target_user
          render json: {
            user_id: target_user.id,
            username: target_user.username,
            nickname: target_user.nickname,
            avatar_url: target_user.avatar_url,
            public_identity_key: target_user.public_identity_key
          }, status: :ok
        else
          render json: { error: "User not found" }, status: :not_found
        end
      end

      private

      def profile_payload(user)
        {
          user_id: user.id,
          username: user.username,
          nickname: user.nickname,
          avatar_url: user.avatar_url,
          email: user.email,
          phone_number: user.phone_number,
          public_identity_key: user.public_identity_key,
          reputation_score: user.reputation_score
        }
      end
    end
  end
end
