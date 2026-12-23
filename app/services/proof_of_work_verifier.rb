require "digest"
require "securerandom"

class ProofOfWorkVerifier
  DIFFICULTY_PREFIX = "0000" # 4 hex zeroes (~16 leading bits, ~3 seconds on mobile device)
  CHALLENGE_TTL = 600 # 10 minutes

  def self.generate_challenge
    salt = SecureRandom.hex(16)
    timestamp = Time.current.to_i
    signature = generate_challenge_signature(salt, timestamp)

    {
      salt: salt,
      timestamp: timestamp,
      difficulty: DIFFICULTY_PREFIX,
      signature: signature
    }
  end

  def self.verify(salt:, timestamp:, nonce:, identity_key:, challenge_signature:)
    # 1. Check expiration
    return false if Time.current.to_i - timestamp.to_i > CHALLENGE_TTL

    # 2. Check challenge integrity
    expected_sig = generate_challenge_signature(salt, timestamp)
    return false unless secure_compare(challenge_signature, expected_sig)

    # 3. Check PoW condition: SHA256(salt + timestamp + nonce + identity_key) starts with DIFFICULTY_PREFIX
    raw = "#{salt}:#{timestamp}:#{nonce}:#{identity_key}"
    hash = Digest::SHA256.hexdigest(raw)

    hash.start_with?(DIFFICULTY_PREFIX)
  end

  private

  def self.secret_key
    ENV.fetch("AEGIS_POW_SECRET") { "aegis-pow-master-secret-key-32chars!" }
  end

  def self.generate_challenge_signature(salt, timestamp)
    OpenSSL::HMAC.hexdigest("SHA256", secret_key, "#{salt}:#{timestamp}")
  end

  def self.secure_compare(a, b)
    Rack::Utils.secure_compare(a.to_s, b.to_s)
  rescue
    false
  end
end
