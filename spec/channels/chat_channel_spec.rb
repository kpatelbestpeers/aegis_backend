require "rails_helper"

RSpec.describe ChatChannel, type: :channel do
  let(:sender) do
    User.create!(
      public_identity_key: "sender_identity_pub_key_hex_sample",
      proof_of_work_token: "sender_pow_token"
    )
  end

  let(:recipient) do
    User.create!(
      public_identity_key: "recipient_identity_pub_key_hex_sample",
      proof_of_work_token: "recipient_pow_token"
    )
  end

  it "subscribes and routes sealed-sender payload and purges on acknowledge" do
    stub_connection current_user: recipient
    subscribe

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from("chat_user_#{recipient.id}")

    # Route message
    delivery_token = "token_abc123"
    perform :send_payload, {
      "recipient_id" => recipient.id,
      "encrypted_payload" => "sealed_encrypted_envelope_bytes",
      "ephemeral_delivery_token" => delivery_token
    }

    # Verify message was recorded in undelivered messages
    expect(UndeliveredMessage.where(ephemeral_delivery_token: delivery_token)).to exist

    # Acknowledge receipt
    perform :acknowledge, { "delivery_token" => delivery_token }

    # Zero-metadata verification: message is purged immediately
    expect(UndeliveredMessage.where(ephemeral_delivery_token: delivery_token)).not_to exist
  end
end
