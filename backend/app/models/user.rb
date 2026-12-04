# A generated demo player. Each belongs to a DemoSession; one session may control
# several users (hot-seat). There are no passwords, emails or profiles.
class User < ApplicationRecord

  belongs_to :demo_session
  has_many :owner_games, class_name: 'Game', foreign_key: 'host_id', dependent: :destroy
  has_many :players, foreign_key: 'user_id', dependent: :destroy
  has_many :games, through: :players

  validates :username, presence: true, length: { maximum: 40 }
  validates :seat, inclusion: { in: 1..4 }

end
