require "test_helper"

class BotTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  def computer_game(clans)
    demo = DemoSession.open!
    human = demo.add_user!
    game = Game.create_for_demo!(human)
    (clans - 1).times { game.add_player!(demo.add_user!(bot: true)) }
    game.start!
    [demo, human, game]
  end

  # Plays the human's turn with the first legal move and placements.
  def human_turn(game, human)
    board = game.board
    loop do
      game.reload
      break unless game.turn == "red" && game.status == "in progress"
      if game.phase == "move"
        from, to = Bot::BOARD_SQUARES.lazy.select { |sq| board.reload[sq].start_with?("r") }
                                      .map { |sq| [sq, board.legal_moves(sq).values_at(:moves, :captures).flatten.first] }
                                      .find { |_, to| to }
        assert game.play!(from, to, human.id), "human move failed"
      else
        from = %w[loc101 loc102 loc103 loc104].find { |l| board.reload[l].start_with?("r") }
        to = board.camp("red").find { |_, v| v.start_with?("em") }&.first&.to_s
        assert game.play!(from, to, human.id), "human placement failed"
      end
    end
  end

  test "bots play their whole turns and hand back to the human" do
    _, human, game = computer_game(4)
    3.times do |round|
      human_turn(game, human)
      perform_enqueued_jobs { game.reload.run_bots }
      game.reload
      break if game.status == "complete"
      assert_equal "red", game.turn, "round #{round + 1}: bots didn't hand the turn back"
      assert_equal "move", game.phase
    end
  end

  test "a bot takes a free piece and won't hang its queen" do
    _, _, game = computer_game(2)
    board = game.board
    Bot::BOARD_SQUARES.each { |sq| board[sq] = "em_s_highlight--none" unless board[sq].start_with?("xx") }
    board.update!(loc21: "rk_a_highlight--none", loc55: "bk_a_highlight--none",
                  loc33: "bq_a_highlight--none", loc35: "rp_a_highlight--none")
    game.update!(turn: "blue", phase: "move")
    # The blue queen should take the undefended red pawn on loc35.
    assert_equal %w[loc33 loc35], Bot.new(game.reload, random: Random.new(1)).choose_move
  end

  test "a bot takes a king over anything else" do
    _, _, game = computer_game(2)
    board = game.board
    Bot::BOARD_SQUARES.each { |sq| board[sq] = "em_s_highlight--none" unless board[sq].start_with?("xx") }
    board.update!(loc22: "rk_a_highlight--none", loc55: "bk_a_highlight--none",
                  loc33: "bq_a_highlight--none", loc35: "rq_a_highlight--none")
    game.update!(turn: "blue", phase: "move")
    assert_equal %w[loc33 loc22], Bot.new(game.reload).choose_move
  end

  test "a bot moves its queen out of danger rather than leave it" do
    _, _, game = computer_game(2)
    board = game.board
    Bot::BOARD_SQUARES.each { |sq| board[sq] = "em_s_highlight--none" unless board[sq].start_with?("xx") }
    # Red rook on loc31 attacks the blue queen on loc34; blue also has a pawn it could push.
    board.update!(loc21: "rk_a_highlight--none", loc56: "bk_a_highlight--none",
                  loc31: "rr_a_highlight--none", loc34: "bq_a_highlight--none", loc46: "bp_a_highlight--none")
    game.update!(turn: "blue", phase: "move")
    from, = Bot.new(game.reload, random: Random.new(2)).choose_move
    assert_includes %w[loc34], from
  end

  test "bots only make legal moves over 20 rounds of a 3-clan game" do
    _, human, game = computer_game(3)
    20.times do
      human_turn(game, human)
      break if game.reload.status == "complete"
      perform_enqueued_jobs { game.run_bots }
      break if game.reload.status == "complete"
      assert_equal "red", game.turn
    end
  end

  test "the visitor can't move for a computer clan" do
    demo, _, game = computer_game(2)
    game.update!(turn: "blue")
    assert_nil demo.acting_user_id(game)
    assert_equal 1, demo.package[:users].size
  end

  test "the game ends when the last human is knocked out" do
    _, human, game = computer_game(3)
    game.players.find_by(user_id: human.id).update!(status: "loser")
    assert game.end_if_no_humans!
    assert_equal "complete", game.reload.status
  end
  test "a bot holds its king back while it has other pieces to place" do
    _, _, game = computer_game(2)
    board = game.board
    board.update!(loc201: "bk_s_highlight--none", loc202: "bq_s_highlight--none",
                  loc26: "em_s_highlight--none")
    game.update!(turn: "blue", phase: "place")
    from, = Bot.new(game.reload).choose_placement
    refute_equal "loc201", from
    # With only the king left in hand, it places the king.
    board.update!(loc202: "em_s_highlight--none", loc203: "em_s_highlight--none", loc204: "em_s_highlight--none")
    assert_equal "loc201", Bot.new(game.reload).choose_placement.first
  end
end
