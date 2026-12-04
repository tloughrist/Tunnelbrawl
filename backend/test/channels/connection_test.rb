require "test_helper"

class ApplicationCable::ConnectionTest < ActionCable::Connection::TestCase
  test "rejects a connection without a demo session" do
    assert_reject_connection { connect }
  end

  test "rejects an expired demo session" do
    demo = DemoSession.open!
    demo.update_columns(last_seen_at: 1.day.ago)
    assert_reject_connection { connect session: { demo_session_id: demo.id } }
  end

  test "accepts a live demo session" do
    demo = DemoSession.open!
    connect session: { demo_session_id: demo.id }
    assert_equal demo, connection.demo_session
  end
end
