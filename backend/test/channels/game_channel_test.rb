require "test_helper"

class GameChannelTest < ActionCable::Channel::TestCase
  setup do
    @demo = DemoSession.open!
    @game = Game.create_for_demo!(@demo.add_user!)
  end

  test "a player of the game may subscribe" do
    stub_connection demo_session: @demo
    subscribe id: @game.id
    assert subscription.confirmed?
    assert_has_stream "game#{@game.id}"
  end

  test "anyone else is rejected" do
    stub_connection demo_session: DemoSession.open!
    subscribe id: @game.id
    assert subscription.rejected?
  end
end
