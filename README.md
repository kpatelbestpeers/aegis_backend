# Aegis Backend: Zero-Metadata E2EE & WebRTC Signaling Service

Built with **Ruby on Rails 8 (API-Only)**, **PostgreSQL 16**, **Redis 7**, and **Coturn (STUN/TURN)**.

---

## Architectural Highlights

1. **Zero-Phone-Number Authentication & Anti-Sybil PoW**:
   - Cryptographic challenge endpoint (`/api/v1/auth/challenge`).
   - Clients must solve a local cryptographic challenge (~3 seconds) before registration is approved.

2. **Zero-Metadata Sealed-Sender Routing**:
   - ActionCable `ChatChannel` broadcasts encrypted envelopes to recipients via Redis Pub/Sub.
   - When recipients acknowledge receipt, envelopes are **instantly purged** from PostgreSQL (`UndeliveredMessage.purge_for_token!`).
   - The backend never logs sender identifiers for messages in transit.

3. **PreKey Bundle Distribution**:
   - Manages Identity Keys, Signed PreKeys, and One-Time PreKeys for Signal Protocol Extended Triple Diffie-Hellman (X3DH).

4. **Client-Initiated Abuse Reporting**:
   - When a recipient reports spam or malicious behavior, they submit the client-decrypted message chain along with the sender's cryptographic ratchet signature.
   - The backend validates the signature against the sender's public identity key without needing to compromise other past/future messages or global keys.

5. **Spatial WebRTC Signaling & Coturn Credentials**:
   - `/api/v1/turn_credentials` generates time-limited HMAC-SHA1 STUN/TURN tokens.
   - ActionCable `SignalingChannel` coordinates SDP offers/answers, ICE candidates, 2D avatar coordinates for proximity audio, and co-browsing canvas synchronization.

---

## Quickstart (Docker Compose)

```bash
docker compose up --build
```

Services exposed:
- **Rails 8 API & WebSockets**: `http://localhost:3000` (Cable at `ws://localhost:3000/cable`)
- **PostgreSQL 16**: `localhost:5432`
- **Redis 7**: `localhost:6379`
- **Coturn STUN/TURN**: `localhost:3478` (UDP/TCP)

---

## Running Test Suite

```bash
bundle exec rspec
```
