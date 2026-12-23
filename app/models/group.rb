class Group < ApplicationRecord
  belongs_to :creator, class_name: "User"
  has_many :group_memberships, dependent: :destroy
  has_many :members, through: :group_memberships, source: :user
  has_many :chat_messages, dependent: :destroy

  validates :name, presence: true

  def active_memberships
    group_memberships.where(status: "active")
  end

  def admin?(user)
    group_memberships.exists?(user_id: user.id, role: "admin", status: "active")
  end

  def active_member?(user)
    group_memberships.exists?(user_id: user.id, status: "active")
  end
end
