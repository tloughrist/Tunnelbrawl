# Demo mode: real accounts are gone. Visitors get a throwaway DemoSession that owns
# 1-4 generated users (one per clan they control). Everything a session owns is
# deleted when the visitor leaves or the session expires.
#
# Hard caps live in the database as "numbered slot" constraints (a CHECK on the
# range plus a UNIQUE index), so a bug in the Rails code cannot exceed them:
#   - at most 15 demo sessions at once      (demo_sessions.slot 1..15, unique)
#   - at most 4 users per demo session      (users.seat 1..4, unique per session)
#   - at most 1 game per host               (games.host_id unique)
#   - at most 4 players per game            (players.color in 4 colours, unique per game)
#   - short generated names and titles      (length checks)
class DemoMode < ActiveRecord::Migration[8.0]
  def up
    # Any existing rows belong to the old account system: clear them out.
    execute "TRUNCATE boards, players, games, friendships, users RESTART IDENTITY CASCADE"

    drop_table :friendships

    create_table :demo_sessions do |t|
      t.integer :slot, null: false
      t.datetime :last_seen_at, null: false
      t.datetime :leaving_at
      t.timestamps
    end
    add_index :demo_sessions, :slot, unique: true
    add_check_constraint :demo_sessions, "slot BETWEEN 1 AND 15", name: "demo_sessions_slot_range"

    remove_column :users, :password_digest
    remove_column :users, :email
    remove_column :users, :pic_url
    add_reference :users, :demo_session, null: false, foreign_key: { on_delete: :cascade }
    add_column :users, :seat, :integer, null: false
    add_index :users, [:demo_session_id, :seat], unique: true
    add_check_constraint :users, "seat BETWEEN 1 AND 4", name: "users_seat_range"
    add_check_constraint :users, "char_length(username) <= 40", name: "users_username_length"

    remove_column :games, :email_notifications
    remove_column :games, :public
    add_column :games, :invite_token, :string
    add_index :games, :invite_token, unique: true
    remove_index :games, :host_id
    add_index :games, :host_id, unique: true
    add_check_constraint :games, "char_length(title) <= 40", name: "games_title_length"

    add_index :players, [:game_id, :color], unique: true
    add_check_constraint :players, "color IN ('red', 'blue', 'green', 'yellow')", name: "players_color_valid"

    # Deleting a game or user removes its dependent rows even outside Rails.
    remove_foreign_key :boards, :games
    add_foreign_key :boards, :games, on_delete: :cascade
    remove_foreign_key :players, :games
    add_foreign_key :players, :games, on_delete: :cascade
    remove_foreign_key :players, :users
    add_foreign_key :players, :users, on_delete: :cascade
    remove_foreign_key :games, :users, column: :host_id
    add_foreign_key :games, :users, column: :host_id, on_delete: :cascade
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
