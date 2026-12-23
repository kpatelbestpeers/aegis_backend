module Api
  module V1
    class TurnCredentialsController < ApplicationController
      # GET /api/v1/turn_credentials
      # Issues short-lived STUN/TURN tokens for WebRTC spatial calls
      def show
        credentials = TurnCredentialService.issue_credentials(
          current_user.id,
          host_override: request.host
        )
        render json: credentials, status: :ok
      end
    end
  end
end
