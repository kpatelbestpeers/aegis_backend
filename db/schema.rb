# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_12_03_000001) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pgcrypto"

  create_table "abuse_reports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "reporter_id", null: false
    t.uuid "target_user_id", null: false
    t.text "decrypted_evidence", null: false
    t.text "cryptographic_signature", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status"], name: "index_abuse_reports_on_status"
    t.index ["target_user_id"], name: "index_abuse_reports_on_target_user_id"
  end

  create_table "chat_messages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "ephemeral_delivery_token", null: false
    t.uuid "sender_id", null: false
    t.uuid "recipient_id"
    t.uuid "group_id"
    t.text "encrypted_payload", null: false
    t.string "status", default: "sent", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ephemeral_delivery_token"], name: "index_chat_messages_on_ephemeral_delivery_token"
    t.index ["group_id", "created_at"], name: "index_chat_messages_on_group_id_and_created_at"
    t.index ["sender_id", "recipient_id", "created_at"], name: "idx_on_sender_id_recipient_id_created_at_73690994f2"
  end

  create_table "contacts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "contact_user_id", null: false
    t.string "nickname", null: false
    t.boolean "is_air_gapped", default: false, null: false
    t.boolean "is_blocked", default: false, null: false
    t.text "last_message_preview"
    t.datetime "last_message_timestamp"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "contact_user_id"], name: "index_contacts_on_user_id_and_contact_user_id", unique: true
  end

  create_table "group_memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "group_id", null: false
    t.uuid "user_id", null: false
    t.string "role", default: "member", null: false
    t.string "status", default: "invited", null: false
    t.uuid "invited_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["group_id", "user_id"], name: "index_group_memberships_on_group_id_and_user_id", unique: true
    t.index ["user_id", "status"], name: "index_group_memberships_on_user_id_and_status"
  end

  create_table "groups", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.text "avatar_url"
    t.uuid "creator_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "media_blobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "uploader_id", null: false
    t.string "content_type", null: false
    t.string "filename"
    t.binary "data", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "pre_keys", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.integer "key_id", null: false
    t.text "public_key", null: false
    t.boolean "is_signed", default: false, null: false
    t.text "signature"
    t.boolean "is_consumed", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "is_consumed", "is_signed"], name: "index_pre_keys_on_user_id_and_is_consumed_and_is_signed"
    t.index ["user_id", "key_id"], name: "index_pre_keys_on_user_id_and_key_id"
  end

  create_table "undelivered_messages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "recipient_id", null: false
    t.text "encrypted_payload", null: false
    t.string "ephemeral_delivery_token", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ephemeral_delivery_token"], name: "index_undelivered_messages_on_ephemeral_delivery_token"
    t.index ["recipient_id"], name: "index_undelivered_messages_on_recipient_id"
  end

  create_table "users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "public_identity_key", null: false
    t.string "proof_of_work_token", null: false
    t.integer "reputation_score", default: 100, null: false
    t.boolean "is_throttled", default: false, null: false
    t.datetime "throttled_until"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "username"
    t.string "nickname"
    t.string "password_digest"
    t.text "encrypted_private_key"
    t.text "avatar_url"
    t.string "email"
    t.string "phone_number"
    t.index ["public_identity_key"], name: "index_users_on_public_identity_key", unique: true
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  add_foreign_key "abuse_reports", "users", column: "reporter_id", on_delete: :cascade
  add_foreign_key "abuse_reports", "users", column: "target_user_id", on_delete: :cascade
  add_foreign_key "chat_messages", "groups", on_delete: :cascade
  add_foreign_key "chat_messages", "users", column: "recipient_id", on_delete: :cascade
  add_foreign_key "chat_messages", "users", column: "sender_id", on_delete: :cascade
  add_foreign_key "contacts", "users", column: "contact_user_id", on_delete: :cascade
  add_foreign_key "contacts", "users", on_delete: :cascade
  add_foreign_key "group_memberships", "groups", on_delete: :cascade
  add_foreign_key "group_memberships", "users", column: "invited_by_id", on_delete: :nullify
  add_foreign_key "group_memberships", "users", on_delete: :cascade
  add_foreign_key "groups", "users", column: "creator_id", on_delete: :cascade
  add_foreign_key "media_blobs", "users", column: "uploader_id", on_delete: :cascade
  add_foreign_key "pre_keys", "users", on_delete: :cascade
  add_foreign_key "undelivered_messages", "users", column: "recipient_id", on_delete: :cascade
end
