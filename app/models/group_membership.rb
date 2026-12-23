class GroupMembership < ApplicationRecord
  ROLES = %w[admin member].freeze
  STATUSES = %w[active invited rejected].freeze

  belongs_to :group
  belongs_to :user
  belongs_to :invited_by, class_name: "User", optional: true

  validates :role, inclusion: { in: ROLES }
  validates :status, inclusion: { in: STATUSES }
  validates :user_id, uniqueness: { scope: :group_id }
end
