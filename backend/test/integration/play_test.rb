require "test_helper"

class PlayTest < ActionDispatch::IntegrationTest
  include DemoTestHelpers

  test "hot-seat: the session moves for whichever clan's turn it is" do
    demo = start_hotseat(2)
    game = Game.find(demo["game_id"])
    start_loc, end_loc = legal_move(game)
    put "/boards/move_piece/#{game.board.id}", params: { start_loc: start_loc, end_loc: end_loc }, as: :json
    assert_response :accepted
  end

  test "an illegal move is refused" do
    demo = start_hotseat(2)
    board = Game.find(demo["game_id"]).board
    put "/boards/move_piece/#{board.id}", params: { start_loc: "loc21", end_loc: "loc99" }, as: :json
    assert_response :not_acceptable
  end

  test "a player cannot move on someone else's turn" do
    host = start_invite
    game = Game.find(host["game_id"])
    open_session do |friend|
      friend.post "/demo/join", params: { token: host["invite_token"] }, as: :json
      put "/games/initialize/#{game.id}", as: :json
      assert_equal "red", game.reload.turn   # the host is red; the friend is blue
      start_loc, end_loc = legal_move(game)
      friend.put "/boards/move_piece/#{game.board.id}", params: { start_loc: start_loc, end_loc: end_loc }, as: :json
      friend.assert_response :forbidden
      friend.put "/boards/show_moves/#{game.board.id}", params: { active_piece: start_loc }, as: :json
      friend.assert_response :forbidden
    end
  end

  test "outsiders cannot touch a game they are not in" do
    demo = start_hotseat(2)
    board = Game.find(demo["game_id"]).board
    open_session do |outsider|
      outsider.post "/demo", params: { mode: "hotseat", clans: 2 }, as: :json
      outsider.put "/boards/clear_highlights/#{board.id}", as: :json
      outsider.assert_response :forbidden
    end
  end

  test "no demo session means no access" do
    demo = start_hotseat(2)
    board_id = Game.find(demo["game_id"]).board.id
    reset!
    put "/boards/clear_highlights/#{board_id}", as: :json
    assert_response :unauthorized
  end

  test "show_moves only accepts a square holding one of the current clan's pieces" do
    demo = start_hotseat(2)
    game = Game.find(demo["game_id"])
    board = game.board
    original_game_id = board.game_id
    %w[game_id id loc999 created_at].each do |bad|
      put "/boards/show_moves/#{board.id}", params: { active_piece: bad }, as: :json
      assert_response :unprocessable_entity, "accepted #{bad.inspect}"
    end
    blue_square = board.attributes.find { |k, v| k.start_with?("loc") && board.is_board?(k) && v.to_s[0] == "b" }.first
    put "/boards/show_moves/#{board.id}", params: { active_piece: blue_square }, as: :json
    assert_response :unprocessable_entity
    assert_equal original_game_id, board.reload.game_id
  end

  test "board writes are rate limited per session" do
    demo = start_hotseat(2)
    board = Game.find(demo["game_id"]).board
    120.times { put "/boards/clear_highlights/#{board.id}", as: :json }
    assert_response :accepted
    put "/boards/clear_highlights/#{board.id}", as: :json
    assert_response :too_many_requests
  end
  test "hot-seat: a full turn is a move then placements, then the next clan plays" do
    demo = start_hotseat(2)
    game = Game.find(demo["game_id"])
    board_id = game.board.id
    start_loc, end_loc = legal_move(game)
    put "/boards/move_piece/#{board_id}", params: { start_loc: start_loc, end_loc: end_loc }, as: :json
    assert_response :accepted
    game.reload
    assert_equal ["red", "place"], [game.turn, game.phase]

    # Place from the hand into each open tunnel-mouth square until the turn passes.
    4.times do
      break unless game.reload.turn == "red" && game.phase == "place"
      board = game.board
      hand_loc = board.attributes.keys.find { |k| k.start_with?("loc") && board.is_hand?(k, "red") && board[k].to_s[0] == "r" }
      target = board.legal_places(hand_loc)[:moves].first.to_s
      put "/boards/show_moves/#{board_id}", params: { active_piece: hand_loc }, as: :json
      assert_response :accepted
      put "/boards/move_piece/#{board_id}", params: { start_loc: hand_loc, end_loc: target }, as: :json
      assert_response :accepted
    end
    game.reload
    assert_equal ["blue", "move"], [game.turn, game.phase]
  end
end
