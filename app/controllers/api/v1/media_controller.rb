require "base64"

module Api
  module V1
    class MediaController < ApplicationController
      MAX_BYTES = 25 * 1024 * 1024 # 25 MB

      skip_before_action :authenticate_user!, only: [:show]

      # POST /api/v1/media
      def create
        binary_data = nil
        content_type = params[:content_type].presence
        filename = params[:filename].presence

        if params[:file].respond_to?(:read)
          binary_data = params[:file].read
          content_type ||= params[:file].content_type
          filename ||= params[:file].original_filename
        else
          raw = params[:data_url].presence || params[:content_base64].presence
          if raw.blank?
            return render json: { error: "Missing media payload" }, status: :unprocessable_entity
          end

          if raw.start_with?("data:") && raw.include?(";base64,")
            header, b64 = raw.split(";base64,", 2)
            content_type ||= header.delete_prefix("data:")
            binary_data = Base64.decode64(b64)
          else
            binary_data = Base64.decode64(raw)
          end
        end

        content_type ||= "application/octet-stream"

        if binary_data.blank?
          return render json: { error: "Empty media data" }, status: :unprocessable_entity
        end

        if binary_data.bytesize > MAX_BYTES
          return render json: { error: "Media file exceeds 25 MB limit" }, status: :payload_too_large
        end

        blob = MediaBlob.create!(
          uploader: current_user,
          content_type: content_type,
          filename: filename,
          data: binary_data
        )

        render json: {
          id: blob.id,
          media_url: "/api/v1/media/#{blob.id}",
          content_type: blob.content_type,
          size: binary_data.bytesize
        }, status: :created
      rescue ArgumentError => e
        render json: { error: "Invalid base64 encoding: #{e.message}" }, status: :unprocessable_entity
      end

      # GET /api/v1/media/:id
      def show
        blob = MediaBlob.find_by(id: params[:id])
        unless blob
          return render json: { error: "Media not found" }, status: :not_found
        end

        bytes = blob.data
        total_size = bytes.bytesize
        response.headers["Accept-Ranges"] = "bytes"
        response.headers["Cache-Control"] = "public, max-age=31536000"

        if request.headers["Range"].present? && request.headers["Range"] =~ /bytes=(\d+)-(\d*)/
          range_start = Regexp.last_match(1).to_i
          range_end = Regexp.last_match(2).present? ? Regexp.last_match(2).to_i : (total_size - 1)
          range_end = [range_end, total_size - 1].min

          if range_start > range_end || range_start >= total_size
            response.headers["Content-Range"] = "bytes */#{total_size}"
            return head :range_not_satisfiable
          end

          chunk_length = range_end - range_start + 1
          response.headers["Content-Range"] = "bytes #{range_start}-#{range_end}/#{total_size}"
          response.headers["Content-Length"] = chunk_length.to_s
          send_data bytes.byteslice(range_start, chunk_length),
                    type: blob.content_type,
                    disposition: "inline",
                    status: :partial_content
        else
          send_data bytes,
                    type: blob.content_type,
                    disposition: "inline",
                    filename: blob.filename
        end
      end
    end
  end
end
