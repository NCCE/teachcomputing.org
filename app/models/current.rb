# Per-request (and per-job) state. Rails resets these attributes at the start
# and end of every request and Sidekiq job, so nothing leaks between them.
class Current < ActiveSupport::CurrentAttributes
  # Achiever::Course::Template records keyed by activity code, built once per
  # request by Achiever::Course::Template.templates_by_activity_code.
  attribute :course_templates_by_activity_code
end
