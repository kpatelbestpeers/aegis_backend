class User < ApplicationRecord
  has_many :pre_keys, dependent: :destroy
  has_many :undelivered_messages, foreign_key: :recipient_id, dependent: :destroy
  has_many :contacts, dependent: :destroy
  has_many :group_memberships, dependent: :destroy
  has_many :groups, through: :group_memberships
  has_many :filed_abuse_reports, class_name: "AbuseReport", foreign_key: :reporter_id, dependent: :destroy
  has_many :received_abuse_reports, class_name: "AbuseReport", foreign_key: :target_user_id, dependent: :destroy

  has_secure_password validations: false

  validates :public_identity_key, presence: true, uniqueness: true
  validates :proof_of_work_token, presence: true
  validates :username, uniqueness: { case_sensitive: false }, allow_nil: true

  before_validation :normalize_username

  scope :active, -> { where(is_throttled: false).or(where("throttled_until < ?", Time.current)) }

  private

  def normalize_username
    self.username = username.to_s.strip.downcase.sub(/^@/, '') if username.present?
  end

  public

  # Fetch PreKey bundle for X3DH initialization
  def prekey_bundle
    signed_prekey = pre_keys.where(is_signed: true).order(created_at: :desc).first
    one_time_prekey = pre_keys.where(is_signed: false, is_consumed: false).lock("FOR UPDATE SKIP LOCKED").first

    # Mark one-time prekey as consumed if found
    one_time_prekey&.update!(is_consumed: true)

    {
      user_id: id,
      identity_key: public_identity_key,
      signed_prekey: signed_prekey ? {
        key_id: signed_prekey.key_id,
        public_key: signed_prekey.public_key,
        signature: signed_prekey.signature
      } : nil,
      one_time_prekey: one_time_prekey ? {
        key_id: one_time_prekey.key_id,
        public_key: one_time_prekey.public_key
      } : nil
    }
  end

  def throttled?
    is_throttled && (throttled_until.nil? || throttled_until > Time.current)
  end

  def apply_penalty!(penalty_points = 25, throttle_duration = 1.hour)
    self.reputation_score = [0, reputation_score - penalty_points].max
    if reputation_score < 50
      self.is_throttled = true
      self.throttled_until = Time.current + throttle_duration
    end
    save!
  end
end
