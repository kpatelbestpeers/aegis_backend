module Api
  module V1
    class PreKeysController < ApplicationController
      # POST /api/v1/pre_keys
      # Uploads signed prekey and a batch of one-time prekeys
      def create
        signed_prekey = params[:signed_prekey] # { key_id: 1, public_key: "...", signature: "..." }
        one_time_prekeys = params[:one_time_prekeys] # [ { key_id: 2, public_key: "..." }, ... ]

        ActiveRecord::Base.transaction do
          if signed_prekey.present?
            current_user.pre_keys.create!(
              key_id: signed_prekey[:key_id],
              public_key: signed_prekey[:public_key],
              signature: signed_prekey[:signature],
              is_signed: true
            )
          end

          if one_time_prekeys.is_a?(Array)
            one_time_prekeys.each do |otp|
              current_user.pre_keys.create!(
                key_id: otp[:key_id],
                public_key: otp[:public_key],
                is_signed: false,
                is_consumed: false
              )
            end
          end
        end

        render json: {
          status: "success",
          unconsumed_prekeys_count: current_user.pre_keys.unconsumed.count
        }, status: :created
      rescue => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      # GET /api/v1/pre_keys/:user_id
      # Fetches public prekey bundle to establish X3DH session
      def show
        target_user = User.find_by(id: params[:user_id])
        unless target_user
          return render json: { error: "Target user not found" }, status: :not_found
        end

        bundle = target_user.prekey_bundle
        render json: bundle, status: :ok
      end
    end
  end
end
