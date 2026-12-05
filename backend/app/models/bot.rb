# A rules-based computer opponent for one clan.
#
# It looks one move ahead using the engine's own legal-move generator: take
# the most valuable capture, don't leave pieces (above all the king) where an
# opponent can take them, and drift toward the centre. It never cheats: every
# action goes through Game#play!, the same validation a human move gets.
class Bot
  VALUES = { "p" => 1, "n" => 3, "b" => 3, "r" => 5, "q" => 9, "k" => 50 }.freeze
  HANDS = { "r" => 101, "b" => 201, "g" => 301, "y" => 401 }.freeze
  BOARD_SQUARES = [12, 13, 14, 15, *(21..26), *(31..36), *(41..46), *(51..56), 62, 63, 64, 65]
                    .map { |n| "loc#{n}" }.freeze

  def initialize(game, random: Random.new)
    @game = game
    @board = game.board
    @color = game.turn
    @code = @color[0]
    @random = random
  end

  # Takes one action (a move, or one placement). Returns true if it acted.
  def act!
    start, finish = @game.phase == "move" ? choose_move : choose_placement
    return false unless start
    @game.play!(start, finish, user_id)
  end

  def choose_move
    candidates = own_squares(@board).flat_map do |from|
      legal = @board.legal_moves(from)
      (legal[:moves] + legal[:captures]).map { |to| [from, to] }
    end
    candidates.max_by { |from, to| score_move(from, to) }
  end

  def choose_placement
    hand = (1..4).map { |i| "loc#{HANDS[@code] + i - 1}" }.select { |loc| @board[loc][0] == @code }
    # A king in hand can't be captured, so hold it back until it's the only piece left.
    others = hand.reject { |loc| @board[loc][1] == "k" }
    hand = others unless others.empty?
    open = @board.camp(@color).select { |_, v| v.to_s[0..1] == "em" }.keys.map(&:to_s)
    hand.product(open).max_by do |from, to|
      value = VALUES[@board[from][1]]
      # Strong pieces go to safe squares; if a square is under attack, put a pawn there.
      (attacked?(@board, to) ? -value : value) + @random.rand * 0.5
    end
  end

  private

  def user_id
    @game.players.find_by(color: @color).user_id
  end

  def score_move(from, to)
    target = @board[to]
    gain =
      if target.start_with?("em") then 0
      elsif target[0] == @code then -VALUES[target[1]]  # kings may take their own pieces
      else VALUES[target[1]]
      end
    after = simulate(from, to)
    # The worst thing an opponent could take from us next, the king above all.
    worst_loss = own_squares(after).select { |sq| attacked?(after, sq) }.map { |sq| VALUES[after[sq][1]] }.max || 0
    gain * 10 - worst_loss * 9 + centrality(to) * 0.3 + @random.rand
  end

  # A throwaway copy of the board with the move made (never saved).
  def simulate(from, to)
    copy = @board.dup
    target = @board[to]
    # Taking a king knocks that clan out: its pieces leave the board (Board#king_cap).
    if target[1] == "k" && target[0] != @code
      BOARD_SQUARES.each { |sq| copy[sq] = "em_s_highlight--none" if copy[sq].to_s[0] == target[0] }
    end
    copy[to] = @board[from].sub(/_\w_/, "_a_")
    copy[from] = "em_s_highlight--none"
    copy
  end

  def own_squares(board)
    BOARD_SQUARES.select { |sq| board[sq].to_s[0] == @code }
  end

  # Can any other clan capture on +square+ on this board?
  def attacked?(board, square)
    BOARD_SQUARES.any? do |sq|
      code = board[sq].to_s[0]
      next false if code == @code || code == "e" || code == "x"
      board.legal_moves(sq)[:captures].include?(square)
    end
  end

  def centrality(loc)
    n = loc[3..].to_i
    row, col = n / 10, n % 10
    -((row - 3.5).abs + (col - 3.5).abs)
  end
end
