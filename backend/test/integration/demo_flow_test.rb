require "test_helper"

class DemoFlowTest < ActionDispatch::IntegrationTest
  include DemoTestHelpers

  test "hot-seat demo creates one user per clan and starts the game" do
    demo = start_hotseat(3)
    assert_equal 3, demo["users"].size
    game = Game.find(demo["game_id"])
    assert_equal "in progress", game.status
    assert_equal %w[blue green red], game.players.pluck(:color).sort
    assert_nil demo["invite_token"], "hot-seat games have nothing to invite to"
  end

  test "rejects an invalid demo request" do
    post "/demo", params: { mode: "hotseat", clans: 7 }, as: :json
    assert_response :unprocessable_entity
    post "/demo", params: { mode: "admin" }, as: :json
    assert_response :unprocessable_entity
    assert_equal 0, DemoSession.count
  end

  test "invite flow: a friend joins with the token and the host starts the game" do
    host = start_invite
    token = host["invite_token"]
    assert token.present?
    game = Game.find(host["game_id"])
    assert_equal "pending", game.status

    open_session do |friend|
      friend.post "/demo/join", params: { token: token }, as: :json
      friend.assert_response :created
      friend.put "/games/initialize/#{game.id}", as: :json
      friend.assert_response :forbidden, "only the host may start the game"
    end

    put "/games/initialize/#{game.id}", as: :json
    assert_response :accepted
    assert_equal "in progress", game.reload.status
    assert_equal 2, DemoSession.count
  end

  test "the game package never exposes the invite token" do
    host = start_invite
    refute_includes Game.find(host["game_id"]).package[:game].keys, "invite_token"
  end

  test "opening your own invite link returns you to your game" do
    host = start_invite
    post "/demo/join", params: { token: host["invite_token"] }, as: :json
    assert_response :ok
    assert_equal host["id"], json["id"]
    assert_equal 1, DemoSession.count
  end

  test "cannot join a game that has started or is full" do
    host = start_hotseat(2)
    token = Game.find(host["game_id"]).invite_token
    open_session do |stranger|
      stranger.post "/demo/join", params: { token: token }, as: :json
      stranger.assert_response :unprocessable_entity
      stranger.post "/demo/join", params: { token: "guess" }, as: :json
      stranger.assert_response :unprocessable_entity
    end
  end

  test "host cannot start with nobody else in the game" do
    host = start_invite
    put "/games/initialize/#{host['game_id']}", as: :json
    assert_response :unprocessable_entity
  end

  test "leaving the demo deletes everything it owned" do
    start_hotseat(4)
    assert_equal 4, User.count
    delete "/demo"
    assert_response :no_content
    assert_equal [0, 0, 0, 0, 0], [DemoSession.count, User.count, Game.count, Player.count, Board.count]
    get "/demo"
    assert_response :unauthorized
  end

  test "when a friend's session ends, the shared game is cancelled for everyone" do
    host = start_invite
    open_session do |friend|
      friend.post "/demo/join", params: { token: host["invite_token"] }, as: :json
      friend.delete "/demo"
    end
    assert_equal 0, Game.count
    get "/demo"
    assert_response :ok
    assert_nil json["game_id"]
  end

  test "the leaving beacon only ends the demo if the visitor doesn't come back" do
    start_hotseat(2)
    post "/demo/leaving"
    assert_response :no_content
    demo = DemoSession.last
    assert demo.leaving_at.present?

    get "/demo"   # e.g. the page was only reloaded
    assert_response :ok
    assert_nil demo.reload.leaving_at

    post "/demo/leaving"
    travel DemoSession::LEAVE_GRACE + 1.second do
      DemoSweepJob.perform_now
    end
    assert_equal 0, DemoSession.count
  end

  test "sweeper ends idle and over-age demos but keeps active ones" do
    start_hotseat(2)
    idle = DemoSession.last
    idle.update_columns(last_seen_at: (DemoSession::IDLE_TIMEOUT + 1.minute).ago)
    open_session { |s| s.post "/demo", params: { mode: "hotseat", clans: 2 }, as: :json }
    old = DemoSession.last
    old.update_columns(created_at: (DemoSession::MAX_AGE + 1.minute).ago)
    open_session { |s| s.post "/demo", params: { mode: "invite" }, as: :json }
    active = DemoSession.last

    DemoSweepJob.perform_now
    assert_equal [active.id], DemoSession.pluck(:id)
  end

  test "an expired session is refused even before the sweeper runs" do
    start_hotseat(2)
    DemoSession.last.update_columns(last_seen_at: 1.day.ago, created_at: 1.day.ago)
    get "/demo"
    assert_response :unauthorized
    assert_equal 0, DemoSession.count
  end

  test "the demo reports busy when all slots are taken" do
    DemoSession::MAX_ACTIVE.times { DemoSession.open! }
    post "/demo", params: { mode: "invite" }, as: :json
    assert_response :service_unavailable
  end

  test "demo creation is rate limited per IP" do
    5.times do
      post "/demo", params: { mode: "invite" }, as: :json
      assert_response :created
    end
    post "/demo", params: { mode: "invite" }, as: :json
    assert_response :too_many_requests
  end
  test "only starting, joining and leaving a demo set the session cookie" do
    start_hotseat(2)
    assert response.headers["Set-Cookie"].to_s.include?("_tunnelbrawl_session")
    get "/demo"
    assert_response :ok
    refute response.headers["Set-Cookie"].to_s.include?("_tunnelbrawl_session"), "GET /demo rewrote the cookie"
    post "/demo/heartbeat"
    refute response.headers["Set-Cookie"].to_s.include?("_tunnelbrawl_session"), "heartbeat rewrote the cookie"
  end

  test "joining from a browser with an older demo replaces it, and that demo is gone" do
    host = start_invite
    open_session do |friend|
      friend.post "/demo", params: { mode: "hotseat", clans: 2 }, as: :json
      old_id = friend.response.parsed_body["id"]
      friend.post "/demo/join", params: { token: host["invite_token"] }, as: :json
      friend.assert_response :created
      refute DemoSession.exists?(old_id)
      friend.get "/demo"
      friend.assert_response :ok
      assert_equal host["game_id"], friend.response.parsed_body["game_id"]
    end
  end

  test "join errors say why" do
    host = start_hotseat(2)
    token = Game.find(host["game_id"]).invite_token
    open_session do |s|
      s.post "/demo/join", params: { token: token }, as: :json
      assert_match(/already started/, s.response.parsed_body["error"])
      s.post "/demo/join", params: { token: "nope" }, as: :json
      assert_match(/isn't valid/, s.response.parsed_body["error"])
    end
  end
  test "the demo package summarizes the game for the home page" do
    start_hotseat(3)
    get "/demo"
    game = response.parsed_body["game"]
    assert_equal "in progress", game["status"]
    assert_equal 3, game["players"]
    assert (game["colors"] - Game::COLORS).empty?
    assert_equal 3, game["colors"].size
  end
  test "a computer demo: visitor is red, bots play the rest" do
    post "/demo", params: { mode: "computer", clans: 3 }, as: :json
    assert_response :created
    body = response.parsed_body
    assert_equal 1, body["users"].size
    game = Game.find(body["game_id"])
    assert_equal "in progress", game.status
    assert_equal 2, game.players.joins(:user).where(users: { bot: true }).count
    assert_equal "red", game.players.find_by(user_id: body["users"][0]["id"]).color
  end
end
