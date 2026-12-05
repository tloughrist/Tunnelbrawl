class GamesController < ApplicationController

  before_action :require_demo

  # Start a pending game once friends have joined, or restart one in progress.
  # Only the host's session may do this.
  def initialize_game
    game = Game.find(params[:game_id])
    return render json: { error: "Not authorized" }, status: :forbidden unless current_demo.user_ids.include?(game.host_id)

    # Locked so a restart can't interleave with a computer clan's move.
    if game.with_lock { game.start! }
      package = game.package
      ActionCable.server.broadcast("game#{game.id}", package)
      render json: package, status: :accepted
    else
      render json: { errors: "Games require 2-4 players." }, status: :unprocessable_entity
    end
  end

end
