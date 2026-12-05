class BoardsController < ApplicationController

  before_action :require_demo
  before_action :load_board
  # Every action here writes to the board, so cap how fast one session can do it.
  rate_limit to: 120, within: 1.minute, by: -> { session[:demo_session_id] },
             store: RATE_LIMIT_STORE, with: -> { too_many_requests }

  # Highlight a piece's legal moves. Only on your own turn: highlights are shared
  # board state that every player sees.
  def show_moves
    return not_your_turn unless acting_user_id
    loc = params[:active_piece].to_s
    # show_legal writes to the attribute named by loc, so it must be a board square
    # holding one of the current clan's pieces (never e.g. "game_id").
    unless loc.match?(/\Aloc\d{2,3}\z/) && @board.has_attribute?(loc) && @board[loc].to_s[0] == @game.turn[0]
      return render json: { error: "Pick one of your own pieces." }, status: :unprocessable_entity
    end
    @board.show_legal(loc)
    broadcast_and_render
  end

  def clear_highlights
    return not_your_turn unless acting_user_id
    @board.clear
    broadcast_and_render
  end

  def move_piece
    user_id = acting_user_id
    return not_your_turn unless user_id
    if @board.move_piece(params[:start_loc].to_s, params[:end_loc].to_s, user_id)
      game = @board.reload.game
      @board.fill_camp
      # Don't rotate turns on a game that a capture just ended.
      game.advance unless game.status == "complete"
      broadcast_and_render
    else
      render json: { error: "Illegal move." }, status: :not_acceptable
    end
  end

  private

  def load_board
    @board = Board.find(params[:board_id])
    @game = @board.game
    render json: { error: "Not authorized" }, status: :forbidden unless current_demo.plays_in?(@game)
  end

  # The user this session controls for the clan whose turn it is (several in hot-seat).
  def acting_user_id
    @game.status == "in progress" && current_demo.acting_user_id(@game)
  end

  def not_your_turn
    render json: { error: "It's not your turn." }, status: :forbidden
  end

  def broadcast_and_render
    package = Game.find(@game.id).package
    ActionCable.server.broadcast("game#{@game.id}", package)
    render json: package, status: :accepted
  end

end
