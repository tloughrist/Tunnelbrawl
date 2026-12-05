require "test_helper"

class DemoSessionTest < ActiveSupport::TestCase
  test "no more than MAX_ACTIVE sessions, enforced in Ruby" do
    DemoSession::MAX_ACTIVE.times { DemoSession.open! }
    assert_raises(DemoSession::Full) { DemoSession.open! }
  end

  test "the database refuses a slot outside the range" do
    assert_raises(ActiveRecord::StatementInvalid) do
      DemoSession.create!(slot: DemoSession::MAX_ACTIVE + 1, last_seen_at: Time.current)
    end
  end

  test "the database refuses a fifth user in a session" do
    demo = DemoSession.open!
    4.times { demo.add_user! }
    assert_raises(ActiveRecord::StatementInvalid) do
      User.insert!({ demo_session_id: demo.id, seat: 5, username: "Extra" })
    end
  end

  test "the database refuses a second game for the same host" do
    host = DemoSession.open!.add_user!
    Game.create_for_demo!(host)
    assert_raises(ActiveRecord::RecordNotUnique) do
      Game.insert!({ host_id: host.id, title: "Another", status: "pending" })
    end
  end

  test "the database refuses a fifth player or an unknown colour" do
    demo = DemoSession.open!
    game = Game.create_for_demo!(demo.add_user!)
    3.times { game.add_player!(demo.add_user!) }
    extra = DemoSession.open!.add_user!
    assert_raises(ActiveRecord::RecordNotUnique) do
      Player.insert!({ game_id: game.id, user_id: extra.id, color: "red" })
    end
    assert_raises(ActiveRecord::StatementInvalid) do
      Player.insert!({ game_id: game.id, user_id: extra.id, color: "purple" })
    end
  end

  test "the database refuses long names" do
    demo = DemoSession.open!
    assert_raises(ActiveRecord::StatementInvalid) do
      User.insert!({ demo_session_id: demo.id, seat: 1, username: "x" * 41 })
    end
  end
  test "clans in one demo get different names" do
    demo = DemoSession.open!
    names = 4.times.map { demo.add_user!.username }
    assert_equal 4, names.uniq.size
  end
end
