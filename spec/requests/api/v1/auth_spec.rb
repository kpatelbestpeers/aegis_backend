require "rails_helper"
require "digest"

RSpec.describe "Api::V1::Auth", type: :request do
  describe "GET /api/v1/auth/challenge" do
    it "returns a valid challenge salt and difficulty" do
      get "/api/v1/auth/challenge"
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json["salt"]).to be_present
      expect(json["difficulty"]).to eq("0000")
      expect(json["signature"]).to be_present
    end
  end

  describe "POST /api/v1/auth/register" do
    let(:identity_key) { "ed25519_pub_#{SecureRandom.hex(16)}" }

    it "registers user when given valid PoW solution" do
      get "/api/v1/auth/challenge"
      challenge = JSON.parse(response.body)

      salt = challenge["salt"]
      timestamp = challenge["timestamp"]
      signature = challenge["signature"]

      # Solve PoW
      nonce = 0
      loop do
        raw = "#{salt}:#{timestamp}:#{nonce}:#{identity_key}"
        hash = Digest::SHA256.hexdigest(raw)
        break if hash.start_with?("0000")
        nonce += 1
      end

      post "/api/v1/auth/register", params: {
        salt: salt,
        timestamp: timestamp,
        nonce: nonce.to_s,
        public_identity_key: identity_key,
        challenge_signature: signature
      }

      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      expect(json["user_id"]).to be_present
      expect(json["public_identity_key"]).to eq(identity_key)
    end
  end
end
