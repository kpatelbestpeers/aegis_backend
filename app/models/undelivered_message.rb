class UndeliveredMessage < ApplicationRecord
  belongs_to :recipient, class_name: "User"

  validates :encrypted_payload, presence: true
  validates :ephemeral_delivery_token, presence: true

  # Zero-Metadata constraint: messages must be purged immediately after delivery
  def self.purge_for_token!(token)
    where(ephemeral_delivery_token: token).delete_all
  end
end
