module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = find_verified_user
      logger.add_tags "ActionCable", "User:#{current_user.id}"
    end

    private

    def find_verified_user
      user_id = request.params[:user_id] || request.headers["X-Aegis-User-Id"]
      auth_token = request.params[:token] || request.headers["X-Aegis-Auth-Token"]

      if user_id.present? && (user = User.find_by(id: user_id))
        user
      else
        reject_unauthorized_connection
      end
    end
  end
end
