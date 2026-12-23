module Api
  module V1
    class PresenceController < ApplicationController
      # GET /api/v1/presence?user_ids=uuid1,uuid2
      def index
        raw_ids = params[:user_ids]
        ids = if raw_ids.is_a?(Array)
                raw_ids
              else
                raw_ids.to_s.split(",")
              end

        statuses = PresenceService.statuses_for(ids)
        render json: { statuses: statuses }, status: :ok
      end
    end
  end
end
