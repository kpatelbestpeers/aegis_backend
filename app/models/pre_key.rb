class PreKey < ApplicationRecord
  belongs_to :user

  validates :key_id, presence: true
  validates :public_key, presence: true
  validates :signature, presence: true, if: :is_signed?

  scope :unconsumed, -> { where(is_consumed: false) }
  scope :signed, -> { where(is_signed: true) }
  scope :one_time, -> { where(is_signed: false) }
end
