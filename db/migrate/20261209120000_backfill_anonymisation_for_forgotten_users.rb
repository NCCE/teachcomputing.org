class BackfillAnonymisationForForgottenUsers < ActiveRecord::Migration[8.1]
  # Marks users removed with the old forget! as anonymised, so the checks
  # that now use anonymised_at (sign-in, emails, Achiever syncs) still
  # exclude them once forgotten is dropped.
  #
  # Their removal date was never recorded. updated_at stands in for it,
  # because forget! saved the record. The reason is admin_deleted because
  # they were removed by hand on request.
  #
  # Uses SQL rather than the User model, which ignores forgotten.
  def up
    execute <<~SQL
      UPDATE users
      SET anonymised_at = updated_at, anonymised_reason = 'admin_deleted'
      WHERE forgotten = TRUE AND anonymised_at IS NULL
    SQL
  end

  def down
    # Intentionally left empty: these users stay anonymised on rollback, and
    # raising IrreversibleMigration would block rolling back earlier migrations.
  end
end
