class AddAnonymisationToUsers < ActiveRecord::Migration[8.1]
  def change
    create_enum :anonymisation_reason, %w[retention_cleanse admin_deleted]

    change_table :users, bulk: true do |t|
      t.datetime :anonymised_at
      t.enum :anonymised_reason, enum_type: :anonymisation_reason
      t.check_constraint "(anonymised_reason IS NULL) = (anonymised_at IS NULL)",
        name: "users_anonymised_reason_and_anonymised_at_set_together"
    end
  end
end
