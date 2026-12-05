ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

class ActiveSupport::TestCase
  # Run tests in parallel with specified workers
  parallelize(workers: :number_of_processors)

  # No fixtures: tests build their own demo sessions.

  setup { ApplicationController::RATE_LIMIT_STORE.clear }
end

module DemoTestHelpers
  def json
    JSON.parse(response.body)
  end

  def start_hotseat(clans = 2)
    post "/demo", params: { mode: "hotseat", clans: clans }, as: :json
    assert_response :created
    json
  end

  def start_invite
    post "/demo", params: { mode: "invite" }, as: :json
    assert_response :created
    json
  end

  # A legal [start, end] move for the clan whose turn it is.
  def legal_move(game)
    board = game.board
    color = game.turn[0]
    board.attributes.each do |loc, value|
      next unless loc.start_with?("loc") && board.is_board?(loc) && value.to_s[0] == color
      legal = board.legal_moves(loc)
      target = (legal[:moves] + legal[:captures]).first
      return [loc, target.to_s] if target
    end
    flunk "no legal move found for #{game.turn}"
  end
end
