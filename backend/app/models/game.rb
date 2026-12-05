class Game < ApplicationRecord

  belongs_to :host, class_name: 'User'
  has_one :board, dependent: :destroy
  has_many :players, dependent: :destroy
  has_many :users, through: :players

  COLORS = %w[red blue green yellow].freeze   # join order; turn order is in #advance

  has_secure_token :invite_token

  validates :no_players, numericality: { less_than: 5 }, allow_blank: true
  validates :title, length: { maximum: 40 }

  # A new pending game hosted by +host+, with its board and the host as red.
  def self.create_for_demo!(host)
    transaction do
      game = create!(host: host, title: "Brawl ##{rand(100..999)}", no_players: 1,
                     turn: "red", round: 1, phase: "move", status: "pending")
      game.make_board
      game.add_player!(host)
      game
    end
  end

  def add_player!(user)
    color = (COLORS - players.pluck(:color)).first
    raise ActiveRecord::RecordInvalid, self if color.nil?
    players.create!(user: user, color: color, status: "active", queening: 0)
    update!(no_players: players.count)
    user.update!(current_game: id.to_s)
  end

  # Starts (or restarts) play with whoever has joined. Returns false if there
  # aren't enough players yet.
  def start!
    count = players.count
    return false unless count.between?(2, 4)
    transaction do
      update!(no_players: count, turn: "red", round: 1, phase: "move", status: "in progress")
      board.begin_game(count)
      players.each { |player| player.update!(queening: 0, status: "active") }
    end
    true
  end

  # Makes a move or placement for +user_id+, then rotates the turn as needed.
  # Used for human moves (BoardsController) and computer moves (Bot) alike.
  def play!(start_loc, end_loc, user_id)
    return false unless board.move_piece(start_loc, end_loc, user_id)
    board.reload.fill_camp
    reload
    advance unless status == "complete"
    true
  end

  def bot_turn?
    players.joins(:user).where(color: turn, users: { bot: true }).exists?
  end

  # Hands the turn to the computer if it's a computer clan's turn.
  def run_bots
    BotTurnJob.perform_later(id) if status == "in progress" && bot_turn?
  end

  # When the last human is knocked out, the computer clans would only play on
  # against each other: end the game instead.
  def end_if_no_humans!
    return false unless status == "in progress" && players.joins(:user).where(users: { bot: true }).exists?
    return false if players.joins(:user).where(users: { bot: false }, status: "active").exists?
    update!(status: "complete")
    true
  end

  def make_board
    game = self
    board = Board.create(game_id: game.id)
    board.empty
  end

  def package
    player_arr = self.players.map do |player|
      {id: player[:id], game_id: player[:game_id], user_id: player[:user_id], status: player[:status], color: player[:color], username: player.user[:username], bot: player.user[:bot]}
    end
    # invite_token is deliberately left out: only the host's own session sees it (DemoSession#package).
    {game: {**self.attributes.except("invite_token"), host: self.host[:username], players: player_arr}, board: self.board}
  end

  def advance
    turn = self[:turn]
    phase = self[:phase]
    round = self[:round]
    no_players = self[:no_players]
    if phase == "place"
      # A placement just happened. Keep the SAME player in the place phase so
      # they can place a reinforcement into every open square of their tunnel
      # mouth; only once their camp is full (place_lock?) do we flip to the move
      # phase and pass the turn. (fill_camp blocks the camp with "xx" when a
      # player is out of reserves, which also makes place_lock? true, so a player
      # with no pieces left to place doesn't get stuck here.)
      return self unless place_lock?(turn)
      self[:phase] = "move"
      case no_players
      when 2
        case turn
        when "red"
          self.update({"turn" => "blue"})
          return
        else
          self.update({"turn" => "red"})
          self.update({"round" => round + 1})
        end
      when 3
        case turn
        when "red"
          self.update({"turn" => "green"})
        when "green"
          self.update({"turn" => "blue"})
        else
          self.update({"turn" => "red"})
          self.update({"round" => round + 1})
        end
      when 4
        case turn
        when "red"
          self.update({"turn" => "green"})
        when "green"
          self.update({"turn" => "blue"})
        when "blue"
          self.update({"turn" => "yellow"})
        else
          self.update({"turn" => "red"})
          self.update({"round" => round + 1})
        end
      end
      move_lock?(self[:turn]) ? self.advance : self
    else
      self.update({"phase" => "place"})
      self.board.queen_defect
      place_lock?(self[:turn]) ? self.advance : self
    end
  end

  def move_lock?(turn)
    board = self.board
    pieces = board.attributes.select {|k,v| (v.to_s[0] == turn[0]) && board.is_board?(k.to_s)}
    piece_locs = pieces.keys
    avail_moves = []
    piece_locs.each do |loc|
      legal_hsh = board.legal_moves(loc.to_s)
      legal_movement = *legal_hsh[:moves], *legal_hsh[:captures]
      avail_moves << legal_movement.size
    end
    !avail_moves.any?{|x| x > 0}
  end

  def place_lock?(turn)
    board = self.board
    camp = board.camp(turn)
    empties = camp.select {|k,v| v.to_s[0..1] == "em"}
    empties.size == 0
  end
  
end