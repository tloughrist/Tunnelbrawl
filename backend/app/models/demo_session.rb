# A visitor's throwaway sandbox. It owns the generated users (one per clan the
# visitor controls) and, through them, their game. Ending a session deletes all of it.
#
# Lifecycle:
#   - any request or heartbeat refreshes last_seen_at (and cancels a pending "leaving")
#   - closing or leaving the page sends a beacon that sets leaving_at; if the
#     visitor doesn't come back within LEAVE_GRACE (e.g. it was only a reload),
#     the sweeper ends the session
#   - the sweeper also ends sessions idle for IDLE_TIMEOUT or older than MAX_AGE
class DemoSession < ApplicationRecord
  MAX_ACTIVE   = 15             # also enforced by the slot CHECK + UNIQUE in the database
  IDLE_TIMEOUT = 20.minutes
  MAX_AGE      = 2.hours
  LEAVE_GRACE  = 60.seconds
  TOUCH_EVERY  = 30.seconds     # don't write last_seen_at on every request

  class Full < StandardError; end

  has_many :users, -> { order(:seat) }, dependent: :destroy

  scope :expired, -> {
    now = Time.current
    where(last_seen_at: ...(now - IDLE_TIMEOUT))
      .or(where(created_at: ...(now - MAX_AGE)))
      .or(where(leaving_at: ...(now - LEAVE_GRACE)))
  }

  # Claims a free slot. Raises Full when all MAX_ACTIVE slots are taken.
  def self.open!
    taken = pluck(:slot)
    free = (1..MAX_ACTIVE).to_a - taken
    raise Full if free.empty?
    create!(slot: free.sample, last_seen_at: Time.current)
  rescue ActiveRecord::RecordNotUnique
    # Another request grabbed the same slot at the same moment: try once more.
    retry_slots = (1..MAX_ACTIVE).to_a - pluck(:slot)
    raise Full if retry_slots.empty?
    create!(slot: retry_slots.sample, last_seen_at: Time.current)
  end

  def expired?
    now = Time.current
    last_seen_at < now - IDLE_TIMEOUT ||
      created_at < now - MAX_AGE ||
      (leaving_at.present? && leaving_at < now - LEAVE_GRACE)
  end

  def touch_activity!
    return if leaving_at.nil? && last_seen_at > TOUCH_EVERY.ago
    update_columns(last_seen_at: Time.current, leaving_at: nil)
  end

  def mark_leaving!
    update_columns(leaving_at: Time.current)
  end

  def add_user!(bot: false)
    seat = users.count + 1
    name = DwarfName.generate(users.pluck(:username))
    users.create!(seat: seat, bot: bot, username: bot ? "#{name} (computer)" : name)
  end

  def humans
    users.where(bot: false)
  end

  def game
    Game.joins(:players).where(players: { user_id: user_ids }).first
  end

  # The user this session controls for the clan whose turn it is, if any.
  def acting_user_id(game)
    game.players.where(user_id: humans.select(:id)).find_by(color: game.turn)&.user_id
  end

  def plays_in?(game)
    game.players.where(user_id: user_ids).exists?
  end

  # Ends the demo: any game it takes part in is cancelled (other players are
  # told) and deleted, then the session and its users are deleted.
  def end!
    transaction do
      Game.joins(:players).where(players: { user_id: user_ids }).distinct.each do |game|
        game.update_columns(status: "cancelled")
        ActionCable.server.broadcast("game#{game.id}", game.package)
        User.where(current_game: game.id.to_s).update_all(current_game: "none")
        game.destroy
      end
      destroy!
    end
  end

  def package
    g = game
    {
      id: id,
      users: humans.map { |u| { id: u.id, username: u.username } },
      game_id: g&.id,
      # A short summary for the home page's "your game" card.
      game: g && { id: g.id, title: g.title, status: g.status, round: g.round, turn: g.turn,
                   players: g.players.count, colors: g.players.where(user_id: humans.select(:id)).pluck(:color) },
      invite_token: g&.status == "pending" && g.host.demo_session_id == id ? g.invite_token : nil,
      expires_at: [created_at + MAX_AGE, last_seen_at + IDLE_TIMEOUT].min
    }
  end
end
