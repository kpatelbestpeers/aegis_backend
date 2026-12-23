class ChatMessage < ApplicationRecord
  STATUS_RANK = {
    "sent" => 1,
    "delivered" => 2,
    "read" => 3
  }.freeze

  belongs_to :sender, class_name: "User"
  belongs_to :recipient, class_name: "User", optional: true
  belongs_to :group, optional: true

  validates :ephemeral_delivery_token, presence: true
  validates :encrypted_payload, presence: true
  validates :status, inclusion: { in: STATUS_RANK.keys }

  def self.upgrade_status_for_tokens!(tokens, target_status)
    return if tokens.blank? || !STATUS_RANK.key?(target_status)

    target_rank = STATUS_RANK[target_status]
    allowed_prev = STATUS_RANK.select { |_, rank| rank < target_rank }.keys
    return if allowed_prev.empty?

    where(ephemeral_delivery_token: tokens, status: allowed_prev).update_all(
      status: target_status,
      updated_at: Time.current
    )
  end
end
