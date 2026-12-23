require "rails_helper"
require "digest"

RSpec.describe ProofOfWorkVerifier do
  describe ".generate_challenge" do
    it "generates a valid cryptographic challenge with difficulty prefix and signature" do
      challenge = described_class.generate_challenge

      expect(challenge[:salt]).to be_present
      expect(challenge[:timestamp]).to be_a(Integer)
      expect(challenge[:difficulty]).to eq("0000")
      expect(challenge[:signature]).to be_present
    end
  end

  describe ".verify" do
    let(:challenge) { described_class.generate_challenge }
    let(:identity_key) { "sample_ed25519_identity_public_key_hex_64chars_abcdef0123456789" }

    it "verifies a correct nonce solving the SHA-256 challenge" do
      salt = challenge[:salt]
      timestamp = challenge[:timestamp]
      signature = challenge[:signature]

      # Find a valid nonce matching difficulty "0000"
      nonce = 0
      loop do
        raw = "#{salt}:#{timestamp}:#{nonce}:#{identity_key}"
        hash = Digest::SHA256.hexdigest(raw)
        break if hash.start_with?("0000")
        nonce += 1
      end

      is_valid = described_class.verify(
        salt: salt,
        timestamp: timestamp,
        nonce: nonce.to_s,
        identity_key: identity_key,
        challenge_signature: signature
      )

      expect(is_valid).to be true
    end

    it "rejects an invalid nonce" do
      is_valid = described_class.verify(
        salt: challenge[:salt],
        timestamp: challenge[:timestamp],
        nonce: "invalid_nonce_999999",
        identity_key: identity_key,
        challenge_signature: challenge[:signature]
      )

      expect(is_valid).to be false
    end

    it "rejects an expired challenge" do
      old_timestamp = Time.current.to_i - 1000
      salt = "abc123salt"
      old_sig = described_class.send(:generate_challenge_signature, salt, old_timestamp)

      is_valid = described_class.verify(
        salt: salt,
        timestamp: old_timestamp,
        nonce: "0",
        identity_key: identity_key,
        challenge_signature: old_sig
      )

      expect(is_valid).to be false
    end
  end
end
