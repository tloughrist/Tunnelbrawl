# Ends demo sessions that are idle, too old, or whose page closed and didn't come
# back (see DemoSession). Runs every two minutes (config/recurring.yml).
class DemoSweepJob < ApplicationJob
  queue_as :default

  def perform
    DemoSession.expired.find_each(&:end!)
  end
end
