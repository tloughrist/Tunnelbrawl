# Demo sessions: the only way into the app. No accounts, no passwords.
#
#   POST   /demo           start a demo: { mode: "hotseat", clans: 2..4 } or { mode: "invite" }
#   POST   /demo/join      join a friend's game: { token: "<invite token>" }
#   GET    /demo           the current demo (users, game, invite token, expiry)
#   POST   /demo/heartbeat keep the demo alive while the page is open
#   POST   /demo/leaving   page is closing (sent with navigator.sendBeacon)
#   DELETE /demo           end the demo now
class DemosController < ApplicationController

  before_action :require_demo, only: [:show, :heartbeat, :destroy]
  # These actions change which demo the browser is in, so they may write the cookie.
  before_action(only: [:create, :join, :destroy]) { request.session_options[:skip] = false }

  rate_limit to: 5, within: 1.hour, only: [:create, :join],
             store: RATE_LIMIT_STORE, with: -> { too_many_requests }
  rate_limit to: 10, within: 1.minute, only: [:heartbeat, :leaving],
             by: -> { session[:demo_session_id] || request.remote_ip },
             store: RATE_LIMIT_STORE, with: -> { too_many_requests }

  def create
    mode = params[:mode].to_s
    clans = %w[hotseat computer].include?(mode) ? params[:clans].to_i : 1
    unless %w[hotseat computer invite].include?(mode) && (mode == "invite" || clans.between?(2, 4))
      return render json: { error: "Choose hot-seat or the computer with 2-4 clans, or invite a friend." }, status: :unprocessable_entity
    end

    current_demo&.end!   # starting over replaces any earlier demo in this browser
    demo = open_session!
    return unless demo

    DemoSession.transaction do
      host = demo.add_user!
      game = Game.create_for_demo!(host)
      # Hot-seat: the visitor plays every clan. Computer: the visitor is red, bots play the rest.
      (clans - 1).times { game.add_player!(demo.add_user!(bot: mode == "computer")) }
      game.start! unless mode == "invite"
    end
    render json: demo.reload.package, status: :created
  end

  def join
    game = Game.find_by(invite_token: params[:token].to_s)
    # Opening an invite to a game you're already in just takes you back to it.
    return render json: current_demo.package, status: :ok if game && current_demo&.plays_in?(game)

    error =
      if game.nil? then "This invite link isn't valid any more. The game may have ended."
      elsif game.status != "pending" then "This game has already started, so it can't be joined."
      elsif game.players.count >= 4 then "This game is full (four clans)."
      end
    return render json: { error: error }, status: :unprocessable_entity if error

    current_demo&.end!
    demo = open_session!
    return unless demo

    game.add_player!(demo.add_user!)
    ActionCable.server.broadcast("game#{game.id}", game.package)
    render json: demo.reload.package, status: :created
  end

  def show
    render json: current_demo.package, status: :ok
  end

  def heartbeat
    head :no_content
  end

  # Beacon from a closing page. Mark the session as leaving rather than ending it,
  # so a page reload (which also fires the beacon) doesn't throw the game away.
  def leaving
    demo = DemoSession.find_by(id: session[:demo_session_id])
    demo&.mark_leaving!
    head :no_content
  end

  def destroy
    current_demo.end!
    reset_session
    head :no_content
  end

  private

  def open_session!
    demo = DemoSession.open!
    reset_session   # fresh cookie for the new demo (anti session-fixation)
    session[:demo_session_id] = demo.id
    @current_demo = demo
    demo
  rescue DemoSession::Full
    render json: { error: "The demo is busy right now. Please try again in a few minutes." }, status: :service_unavailable
    nil
  end

end
