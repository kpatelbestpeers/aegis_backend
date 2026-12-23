class AddAuthFieldsToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :username, :string
    add_column :users, :nickname, :string
    add_column :users, :password_digest, :string
    add_column :users, :encrypted_private_key, :text

    add_index :users, :username, unique: true
  end
end
