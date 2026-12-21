class RemoveForgottenFromUsers < ActiveRecord::Migration[8.1]
  def change
    remove_column :users, :forgotten, :boolean, default: false
  end
end
