class AbuseReport < ApplicationRecord
  belongs_to :reporter, class_name: "User"
  belongs_to :target_user, class_name: "User"

  validates :decrypted_evidence, presence: true
  validates :cryptographic_signature, presence: true

  enum :status, { pending: "pending", verified: "verified", dismissed: "dismissed" }
end
