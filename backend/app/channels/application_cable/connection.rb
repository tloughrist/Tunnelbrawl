module ApplicationCable
  # WebSocket connections are only accepted from a browser holding a live demo
  # session (the same encrypted session cookie the API uses; /cable is mounted in
  # the routes, so the session middleware has already decoded it).
  class Connection < ActionCable::Connection::Base
    identified_by :demo_session

    def connect
      self.demo_session = find_demo_session || reject_unauthorized_connection
    end

    private

    def find_demo_session
      id = request.session[:demo_session_id]
      demo = id && DemoSession.find_by(id: id)
      demo unless demo.nil? || demo.expired?
    end
  end
end
