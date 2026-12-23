class AddContactsHistoryMediaAndGroups < ActiveRecord::Migration[8.0]
  def change
    create_table :contacts, id: :uuid do |t|
      t.uuid :user_id, null: false
      t.uuid :contact_user_id, null: false
      t.string :nickname, null: false
      t.boolean :is_air_gapped, default: false, null: false
      t.boolean :is_blocked, default: false, null: false
      t.text :last_message_preview
      t.datetime :last_message_timestamp
      t.timestamps
    end

    add_index :contacts, [:user_id, :contact_user_id], unique: true
    add_foreign_key :contacts, :users, column: :user_id, on_delete: :cascade
    add_foreign_key :contacts, :users, column: :contact_user_id, on_delete: :cascade

    create_table :groups, id: :uuid do |t|
      t.string :name, null: false
      t.text :description
      t.text :avatar_url
      t.uuid :creator_id, null: false
      t.timestamps
    end

    add_foreign_key :groups, :users, column: :creator_id, on_delete: :cascade

    create_table :group_memberships, id: :uuid do |t|
      t.uuid :group_id, null: false
      t.uuid :user_id, null: false
      t.string :role, default: "member", null: false
      t.string :status, default: "invited", null: false
      t.uuid :invited_by_id
      t.timestamps
    end

    add_index :group_memberships, [:group_id, :user_id], unique: true
    add_index :group_memberships, [:user_id, :status]
    add_foreign_key :group_memberships, :groups, on_delete: :cascade
    add_foreign_key :group_memberships, :users, on_delete: :cascade
    add_foreign_key :group_memberships, :users, column: :invited_by_id, on_delete: :nullify

    create_table :chat_messages, id: :uuid do |t|
      t.string :ephemeral_delivery_token, null: false
      t.uuid :sender_id, null: false
      t.uuid :recipient_id
      t.uuid :group_id
      t.text :encrypted_payload, null: false
      t.string :status, default: "sent", null: false
      t.timestamps
    end

    add_index :chat_messages, :ephemeral_delivery_token
    add_index :chat_messages, [:sender_id, :recipient_id, :created_at]
    add_index :chat_messages, [:group_id, :created_at]
    add_foreign_key :chat_messages, :users, column: :sender_id, on_delete: :cascade
    add_foreign_key :chat_messages, :users, column: :recipient_id, on_delete: :cascade
    add_foreign_key :chat_messages, :groups, column: :group_id, on_delete: :cascade

    create_table :media_blobs, id: :uuid do |t|
      t.uuid :uploader_id, null: false
      t.string :content_type, null: false
      t.string :filename
      t.binary :data, null: false
      t.timestamps
    end

    add_foreign_key :media_blobs, :users, column: :uploader_id, on_delete: :cascade
  end
end
