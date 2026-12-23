class ApplicationController < ActionController::API
  before_action :authenticate_user!

  private

  def authenticate_user!
    user_id = request.headers["X-Aegis-User-Id"]
    @current_user = User.find_by(id: user_id)

    unless @current_user
      render json: { error: "Unauthorized access: invalid or missing identity token" }, status: :unauthorized
      return
    end

    if @current_user.throttled?
      render json: { error: "Account temporarily throttled due to policy violation", throttled_until: @current_user.throttled_until }, status: :forbidden
    end
  end

  attr_reader :current_user
end
