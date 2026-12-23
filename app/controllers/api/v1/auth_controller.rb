module Api
  module V1
    class AuthController < ApplicationController
      skip_before_action :authenticate_user!, only: [:challenge, :register, :login, :verify]

      # GET /api/v1/auth/challenge
      # Issues a cryptographic challenge salt to the client
      def challenge
        challenge_data = ProofOfWorkVerifier.generate_challenge
        render json: challenge_data, status: :ok
      end

      # POST /api/v1/auth/register
      # Registers zero-phone-number account after verifying client PoW
      def register
        salt = params[:salt]
        timestamp = params[:timestamp]
        nonce = params[:nonce]
        identity_key = params[:public_identity_key]
        challenge_signature = params[:challenge_signature]
        username = params[:username]
        password = params[:password]
        nickname = params[:nickname]
        avatar_url = params[:avatar_url]
        email = params[:email]
        phone_number = params[:phone_number] || params[:mobile_number]
        encrypted_private_key = params[:encrypted_private_key]

        unless salt && timestamp && nonce && identity_key && challenge_signature
          return render json: { error: "Missing cryptographic challenge parameters" }, status: :unprocessable_entity
        end

        # Verify client solved the 3-second PoW challenge
        is_valid = ProofOfWorkVerifier.verify(
          salt: salt,
          timestamp: timestamp,
          nonce: nonce,
          identity_key: identity_key,
          challenge_signature: challenge_signature
        )

        unless is_valid
          return render json: { error: "Invalid Proof-of-Work solution or expired challenge" }, status: :forbidden
        end

        user = User.find_or_initialize_by(public_identity_key: identity_key)
        user.proof_of_work_token = "#{salt}:#{nonce}"

        if username.present?
          clean_username = username.to_s.strip.downcase.sub(/^@/, '')
          if User.where.not(id: user.id).where("LOWER(username) = ?", clean_username).exists?
            return render json: { error: "Username '#{clean_username}' is already taken" }, status: :conflict
          end
          user.username = clean_username
          user.nickname = nickname.presence || clean_username
        end

        user.password = password if password.present?
        user.encrypted_private_key = encrypted_private_key if encrypted_private_key.present?
        user.avatar_url = avatar_url if avatar_url.present?
        user.email = email if email.present?
        user.phone_number = phone_number if phone_number.present?

        if user.save
          render json: {
            user_id: user.id,
            username: user.username,
            nickname: user.nickname,
            avatar_url: user.avatar_url,
            email: user.email,
            phone_number: user.phone_number,
            public_identity_key: user.public_identity_key,
            reputation_score: user.reputation_score,
            status: "registered"
          }, status: :created
        else
          render json: { errors: user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # POST /api/v1/auth/login
      def login
        username = params[:username].to_s.strip.downcase.sub(/^@/, '')
        password = params[:password].to_s.strip

        if username.blank? || password.blank?
          return render json: { error: "Username and passcode are required" }, status: :unprocessable_entity
        end

        user = User.where("LOWER(username) = ?", username).first
        unless user
          return render json: { error: "No account found with username '#{username}'" }, status: :not_found
        end

        if user.authenticate(password)
          render json: {
            user_id: user.id,
            username: user.username,
            nickname: user.nickname,
            avatar_url: user.avatar_url,
            email: user.email,
            phone_number: user.phone_number,
            public_identity_key: user.public_identity_key,
            encrypted_private_key: user.encrypted_private_key,
            reputation_score: user.reputation_score,
            is_throttled: user.throttled?
          }, status: :ok
        else
          render json: { error: "Incorrect passcode for '#{username}'" }, status: :unauthorized
        end
      end

      # POST /api/v1/auth/logout
      def logout
        PresenceService.mark_offline(current_user.id)
        render json: { status: "logged_out" }, status: :ok
      end

      # POST /api/v1/auth/verify
      def verify
        identity_key = params[:public_identity_key]
        user = User.find_by(public_identity_key: identity_key)

        if user
          render json: {
            user_id: user.id,
            public_identity_key: user.public_identity_key,
            is_throttled: user.throttled?
          }, status: :ok
        else
          render json: { error: "Identity not found" }, status: :not_found
        end
      end
    end
  end
end
