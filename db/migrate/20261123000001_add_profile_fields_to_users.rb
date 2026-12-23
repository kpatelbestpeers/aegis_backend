class AddProfileFieldsToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :avatar_url, :text
    add_column :users, :email, :string
    add_column :users, :phone_number, :string
  end
end
