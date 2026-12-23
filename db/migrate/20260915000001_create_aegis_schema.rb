class CreateAegisSchema < ActiveRecord::Migration[8.0]
  def change
    enable_extension "pgcrypto" unless extension_enabled?("pgcrypto")

    create_table :users, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.string :public_identity_key, null: false
      t.string :proof_of_work_token, null: false
      t.integer :reputation_score, default: 100, null: false
      t.boolean :is_throttled, default: false, null: false
      t.datetime :throttled_until
      t.timestamps
    end
    add_index :users, :public_identity_key, unique: true

    create_table :pre_keys, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.integer :key_id, null: false
      t.text :public_key, null: false
      t.boolean :is_signed, default: false, null: false
      t.text :signature
      t.boolean :is_consumed, default: false, null: false
      t.timestamps
    end
    add_index :pre_keys, [:user_id, :key_id]
    add_index :pre_keys, [:user_id, :is_consumed, :is_signed]

    create_table :undelivered_messages, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :recipient, type: :uuid, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.text :encrypted_payload, null: false
      t.string :ephemeral_delivery_token, null: false
      t.timestamps
    end
    add_index :undelivered_messages, :recipient_id
    add_index :undelivered_messages, :ephemeral_delivery_token

    create_table :abuse_reports, id: :uuid, default: -> { "gen_random_uuid()" } do |t|
      t.references :reporter, type: :uuid, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :target_user, type: :uuid, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.text :decrypted_evidence, null: false
      t.text :cryptographic_signature, null: false
      t.string :status, default: "pending", null: false
      t.timestamps
    end
    add_index :abuse_reports, :target_user_id
    add_index :abuse_reports, :status
  end
end
