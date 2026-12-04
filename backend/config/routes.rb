Rails.application.routes.draw do

  # Demo sessions are the only way in (see DemosController).
  resource :demo, only: [:create, :show, :destroy] do
    post :join
    post :heartbeat
    post :leaving
  end

  # Start or restart a game (host only).
  put "games/initialize/:game_id", to: "games#initialize_game"

  # Play. Each action requires it to be one of your clans' turn.
  put "boards/show_moves/:board_id", to: "boards#show_moves"
  put "boards/clear_highlights/:board_id", to: "boards#clear_highlights"
  put "boards/move_piece/:board_id", to: "boards#move_piece"

  # Live board updates (only for the game's own players; see ApplicationCable::Connection).
  mount ActionCable.server => '/cable'

  # Health check endpoint for uptime checks.
  get "up", to: "rails/health#show", as: :rails_health_check

end
