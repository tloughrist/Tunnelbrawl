class AddBotToUsers < ActiveRecord::Migration[8.0]
  # Computer-controlled clans are users in the visitor's own demo session (so
  # they share its limits and are deleted with it), flagged so the visitor
  # can't move for them.
  def change
    add_column :users, :bot, :boolean, null: false, default: false
  end
end
