# Plays every computer clan's turn until it's a human's turn again (or the game
# ends), one action at a time with a short pause, broadcasting each so players
# watch the moves happen.
class BotTurnJob < ApplicationJob
  queue_as :default

  PAUSE = Rails.env.test? ? 0 : 0.8   # seconds between actions
  MAX_ACTIONS = 60                     # a backstop; a full bot turn is at most 5 actions

  def perform(game_id)
    thinking = 0
    MAX_ACTIONS.times do
      # Don't hold a database connection while pausing; time spent deciding
      # the last action counts toward the pause.
      ActiveRecord::Base.connection_handler.clear_active_connections!
      sleep [PAUSE - thinking, 0].max
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      game = Game.find_by(id: game_id) or return
      # The row lock keeps a restart (or another job) from interleaving with this action.
      outcome = game.with_lock do
        next :done unless game.status == "in progress" && game.bot_turn?
        next :stuck unless Bot.new(game).act!
        game.end_if_no_humans!
        :acted
      end
      Rails.logger.warn("BotTurnJob: game #{game_id} stuck on #{game.turn}/#{game.phase}") if outcome == :stuck
      break unless outcome == :acted
      game = Game.find_by(id: game_id) or return
      ActionCable.server.broadcast("game#{game.id}", game.package)
      thinking = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    end
  end
end
