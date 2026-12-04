class GameChannel < ApplicationCable::Channel

  # Only the game's own players may watch it.
  def subscribed
    game = Game.find_by(id: params[:id])
    return reject unless game && demo_session.plays_in?(game)

    stream_from "game#{game.id}"
    transmit game.package
  end

end
