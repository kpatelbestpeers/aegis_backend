require "openssl"
require "base64"

class TurnCredentialService
  DEFAULT_TTL = 86400 # 24 hours

  def self.issue_credentials(user_id, host_override: nil)
    turn_secret = ENV.fetch("COTURN_SHARED_SECRET") { "aegis-coturn-shared-secret-key-32chars!" }
    turn_realm  = ENV.fetch("COTURN_REALM") { "turn.aegis.internal" }
    turn_host   = ENV.fetch("COTURN_PUBLIC_HOST", nil).presence || host_override.presence || "turn.aegis.internal"
    turn_urls   = [
      "stun:#{turn_host}:3478",
      "turn:#{turn_host}:3478?transport=udp",
      "turn:#{turn_host}:3478?transport=tcp",
      "turns:#{turn_host}:5349?transport=tcp"
    ]

    expiry = Time.current.to_i + DEFAULT_TTL
    username = "#{expiry}:#{user_id}"

    # Coturn HMAC-SHA1 signature
    password = Base64.strict_encode64(
      OpenSSL::HMAC.digest("SHA1", turn_secret, username)
    )

    {
      ice_servers: [
        {
          urls: turn_urls,
          username: username,
          credential: password
        },
        {
          urls: ["stun:stun.l.google.com:19302"]
        }
      ],
      ttl: DEFAULT_TTL,
      expires_at: Time.at(expiry).iso8601
    }
  end
end
