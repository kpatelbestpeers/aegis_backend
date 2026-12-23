class Contact < ApplicationRecord
  belongs_to :user
  belongs_to :contact_user, class_name: "User"

  validates :nickname, presence: true
  validates :contact_user_id, uniqueness: { scope: :user_id }
end
