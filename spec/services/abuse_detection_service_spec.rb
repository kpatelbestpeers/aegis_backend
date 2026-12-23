require "rails_helper"
require "ed25519"
require "base64"

RSpec.describe AbuseDetectionService do
  let(:signing_key) { Ed25519::SigningKey.generate }
  let(:verify_key) { signing_key.verify_key }
  let(:public_identity_key_b64) { Base64.strict_encode64(verify_key.to_bytes) }

  let(:reporter) do
    User.create!(
      public_identity_key: Base64.strict_encode64(Ed25519::SigningKey.generate.verify_key.to_bytes),
      proof_of_work_token: "test_token_1",
      reputation_score: 100
    )
  end

  let(:target_user) do
    User.create!(
      public_identity_key: public_identity_key_b64,
      proof_of_work_token: "test_token_2",
      reputation_score: 100
    )
  end

  describe ".process_report" do
    let(:evidence) { "Encrypted ratchet frame decrypted evidence message: malicious behavior detected" }
    let(:signature) { Base64.strict_encode64(signing_key.sign(evidence)) }

    it "accepts verified cryptographic signature, records report, and penalizes offender" do
      result = described_class.process_report(
        reporter: reporter,
        target_user_id: target_user.id,
        decrypted_evidence: evidence,
        cryptographic_signature: signature
      )

      expect(result[:success]).to be true
      expect(result[:report_id]).to be_present

      target_user.reload
      expect(target_user.reputation_score).to eq(70) # 100 - 30
      expect(AbuseReport.where(target_user: target_user, status: "verified")).to exist
    end

    it "rejects tampered evidence signature" do
      tampered_evidence = "Tampered plaintext message payload"
      result = described_class.process_report(
        reporter: reporter,
        target_user_id: target_user.id,
        decrypted_evidence: tampered_evidence,
        cryptographic_signature: signature
      )

      expect(result[:success]).to be false
      expect(result[:error]).to match(/Cryptographic signature verification failed/)
    end
  end
end
