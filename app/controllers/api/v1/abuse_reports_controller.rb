module Api
  module V1
    class AbuseReportsController < ApplicationController
      # POST /api/v1/abuse_reports
      # Submits signed client-decrypted evidence chain
      def create
        target_user_id = params[:target_user_id]
        decrypted_evidence = params[:decrypted_evidence]
        cryptographic_signature = params[:cryptographic_signature]

        unless target_user_id && decrypted_evidence && cryptographic_signature
          return render json: { error: "Missing required parameters for abuse report" }, status: :unprocessable_entity
        end

        result = AbuseDetectionService.process_report(
          reporter: current_user,
          target_user_id: target_user_id,
          decrypted_evidence: decrypted_evidence,
          cryptographic_signature: cryptographic_signature
        )

        if result[:success]
          render json: {
            status: "verified_and_processed",
            report_id: result[:report_id],
            action_taken: result[:action_taken]
          }, status: :created
        else
          render json: { error: result[:error] }, status: :unprocessable_entity
        end
      end
    end
  end
end
