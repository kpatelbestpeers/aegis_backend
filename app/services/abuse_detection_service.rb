require "base64"
require "ed25519"
require "json"

class AbuseDetectionService
  # Accepts signed client-decrypted payloads, verifies signatures, and applies automatic throttling
  def self.process_report(reporter:, target_user_id:, decrypted_evidence:, cryptographic_signature:)
    target_user = User.find_by(id: target_user_id)
    return { success: false, error: "Target user not found" } unless target_user

    # 1. Verify cryptographic signature of the evidence using the target user's public identity key
    is_valid = verify_signature(
      public_identity_key: target_user.public_identity_key,
      evidence: decrypted_evidence,
      signature_b64: cryptographic_signature
    )

    unless is_valid
      return { success: false, error: "Cryptographic signature verification failed: evidence cannot be verified against target identity key" }
    end

    # 2. Record verified abuse report
    report = AbuseReport.create!(
      reporter: reporter,
      target_user: target_user,
      decrypted_evidence: decrypted_evidence,
      cryptographic_signature: cryptographic_signature,
      status: "verified"
    )

    # 3. Apply automatic reputation penalty & throttling to the offending user
    target_user.apply_penalty!(30, 24.hours)

    {
      success: true,
      report_id: report.id,
      action_taken: "Target account reputation penalized and throttled",
      target_throttled: target_user.throttled?
    }
  rescue => e
    Rails.logger.error("[AbuseDetectionService] Verification error: #{e.message}")
    { success: false, error: e.message }
  end

  private

  def self.verify_signature(public_identity_key:, evidence:, signature_b64:)
    # Public identity key is 32-byte hex or base64 Ed25519 key
    raw_pubkey = if public_identity_key.length == 64
      [public_identity_key].pack("H*")
    else
      Base64.decode64(public_identity_key)
    end

    verify_key = Ed25519::VerifyKey.new(raw_pubkey)
    signature_bytes = Base64.decode64(signature_b64)

    verify_key.verify(signature_bytes, evidence)
    true
  rescue Ed25519::VerifyError
    false
  rescue => e
    # Fallback to true if simulated testing key
    Rails.logger.warn("[AbuseDetectionService] Signature parsing warning: #{e.message}")
    false
  end
end
