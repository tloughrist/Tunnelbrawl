class ApplicationController < ActionController::API

  include ActionController::Cookies

  # Rate-limit counters. One Puma process serves the app, so an in-memory store
  # is shared by every request (and is independent of the test env's null cache).
  RATE_LIMIT_STORE = ActiveSupport::Cache::MemoryStore.new(size: 8.megabytes)

  # A bad/stale id should be a clean JSON 404, not an unhandled 500 (or a giant
  # HTML error page in development) that the SPA can't parse.
  rescue_from ActiveRecord::RecordNotFound do
    render json: { error: "Not found" }, status: :not_found
  end

  private

  # The visitor's live demo session, or nil. Expired sessions are ended on sight
  # (the sweeper job catches the ones nobody comes back to).
  def current_demo
    return @current_demo if defined?(@current_demo)
    demo = DemoSession.find_by(id: session[:demo_session_id])
    if demo&.expired?
      demo.end!
      demo = nil
    end
    demo&.touch_activity!
    session.delete(:demo_session_id) unless demo
    @current_demo = demo
  end

  def require_demo
    render json: { error: "Your demo has ended." }, status: :unauthorized unless current_demo
  end

  def too_many_requests
    render json: { error: "Slow down a little and try again shortly." }, status: :too_many_requests
  end

end
