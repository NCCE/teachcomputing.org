require "audited"

# #school_name is the school or college name to print onto the I Belong certificate PDF
class User < ApplicationRecord
  # Matches the marker used by the CRUP anonymise endpoint.
  ANONYMISED_MARKER = "ANONYMISED".freeze

  # Why a user was anonymised. Matches the values used in CRUP.
  # instance_methods: false stops the enum defining bang methods such as
  # admin_deleted!, which would set the reason without anonymised_at and
  # break the check constraint. Use anonymise! instead.
  enum :anonymised_reason, {
    retention_cleanse: "retention_cleanse",
    admin_deleted: "admin_deleted"
  }, instance_methods: false, scopes: false

  validates :first_name, presence: true
  validates :last_name, presence: true
  validates :stem_achiever_contact_no, presence: true, uniqueness: true
  validates :stem_credentials_access_token, presence: true
  validates :stem_credentials_expires_at, presence: true
  validates :stem_user_id, uniqueness: true, allow_nil: true
  # WARNING: We are consiously choosing not to have a unique constraint on
  # emails
  validates :email, presence: true
  validates :teacher_reference_number, uniqueness: true, if: proc { |u| u.teacher_reference_number.present? }

  attr_encrypted :stem_credentials_access_token, key: Rails.application.config.stem_credentials_access_token
  attr_encrypted :stem_credentials_refresh_token, key: Rails.application.config.stem_credentials_refresh_token

  has_many :achievements, dependent: :restrict_with_exception
  has_many :activities, through: :achievements
  has_many :assessment_attempts, dependent: :destroy
  has_many :feedback_comments, dependent: :restrict_with_exception
  has_many :user_programme_enrolments, dependent: :restrict_with_exception
  has_many :programmes, through: :user_programme_enrolments
  has_many :resource_users, dependent: :nullify
  has_many :questionnaire_response, dependent: :nullify
  has_many :sent_emails

  after_create :schedule_fetching_of_course_bookings

  audited only: %i[first_name last_name stem_achiever_contact_no stem_user_id], on: :update, comment_required: false
  alias_method :support_audits, :audits

  def self.from_auth(id, credentials, info)
    user = where(stem_achiever_contact_no: info.achiever_contact_no).first_or_initialize

    users_with_new_email_count = User.where(email: info.email.downcase).count

    if user.persisted?
      if user.email == info.email.downcase
        Sentry.capture_message("User #{user.email}-#{id} logged in with duplicate email", level: :log) if users_with_new_email_count >= 2
      elsif users_with_new_email_count >= 1
        Sentry.capture_message("User #{user.email}-#{id} logged renaming to duplicated email #{info.email.downcase}", level: :warning)
      end
    elsif users_with_new_email_count >= 1
      Sentry.capture_message("User #{id} created with duplicated email #{info.email.downcase}", level: :warning)
    end

    user.auth0_id = id
    user.stem_user_id = info.stem_user_id if info.stem_user_id.present?
    user.first_name = info.first_name
    user.last_name = info.last_name
    user.email = info.email.downcase
    user.stem_achiever_contact_no = info.achiever_contact_no
    user.stem_credentials_access_token = credentials.token
    user.stem_credentials_refresh_token = credentials.refresh_token
    user.stem_credentials_expires_at = Time.zone.at(credentials.expires_at)
    user.stem_achiever_organisation_no = info.achiever_organisation_no.presence
    user.last_sign_in_at = Time.current
    user.school_name = info.school_name

    user.save!

    user
  end

  def sorted_completed_cpd_achievements_by(programme:)
    achievements.includes(:activity).with_courses.in_state(:complete)
      .belonging_to_programme(programme)
      .with_most_recent_transition
      .order("most_recent_achievement_transition.updated_at")
  end

  def enrolments
    user_programme_enrolments
  end

  def enrolled_on_programme_pathway?(programme:, pathway:)
    enrolment = user_programme_enrolments.find_by(programme:, pathway:)
    return false if enrolment.blank?

    !enrolment.in_state?(:unenrolled)
  end

  def programme_enrolment_state(programme_id)
    enrolment = user_programme_enrolments.find_by(programme_id:)
    return "Not enrolled" unless enrolment

    enrolment.current_state
  end

  def programme_pathway(programme)
    enrolment = user_programme_enrolments.find_by(programme:)
    enrolment&.pathway
  end

  def schedule_fetching_of_course_bookings
    Achiever::FetchUsersCompletedCoursesFromAchieverJob.perform_later(self)
  end

  # Overwrites the user's personal data in one conditional UPDATE, so it's
  # atomic and skips validations, callbacks and auditing (no audit row is
  # written with the real names). Other tables aren't touched. The contact
  # and organisation numbers are kept so the record can still be matched to
  # D365.
  #
  # reason is one of anonymised_reasons: retention_cleanse for the cleanse
  # run, admin_deleted when someone removes the user by hand.
  #
  # Returns true if this call anonymised the user, and false if the user was
  # already anonymised (including by an overlapping call). Only the true path
  # reloads, so after false this object may be stale: call reload before
  # reading its attributes.
  def anonymise!(reason:)
    raise ArgumentError, "unknown anonymised reason: #{reason.inspect}" unless User.anonymised_reasons.key?(reason.to_s)

    now = Time.current

    updated = User.where(id:, anonymised_at: nil).update_all(
      first_name: ANONYMISED_MARKER,
      last_name: ANONYMISED_MARKER,
      school_name: ANONYMISED_MARKER,
      email: ANONYMISED_MARKER,
      teacher_reference_number: nil,
      stem_user_id: nil,
      auth0_id: nil,
      encrypted_stem_credentials_access_token: nil,
      encrypted_stem_credentials_access_token_iv: nil,
      encrypted_stem_credentials_refresh_token: nil,
      encrypted_stem_credentials_refresh_token_iv: nil,
      stem_credentials_expires_at: now,
      future_learn_organisation_memberships: [],
      forgotten: true,
      anonymised_at: now,
      anonymised_reason: reason.to_s
    )

    return false if updated.zero?

    reload
    true
  end

  def forget!
    return if forgotten

    attributes.each do |name, _value|
      next if %w[id created_at updated_at anonymised_at anonymised_reason].include?(name) || name.match(/_token/)

      self[name] = case name.to_sym
      when :email
        "#{id}@devnull-ncce.slcs.ac.uk"
      when :stem_credentials_expires_at
        DateTime.now
      when :future_learn_organisation_memberships
        []
      when :forgotten
        true
      when :last_sign_in_at
        nil
      else
        id
      end
    end

    self.stem_credentials_access_token = SecureRandom.hex(8)
    self.stem_credentials_refresh_token = SecureRandom.hex(8)

    achievements_with_attachments = achievements.with_attachments
    achievements_with_attachments.each do |achievement|
      achievement.supporting_evidence.purge
    end

    save!
  end

  def full_name
    "#{first_name} #{last_name}"
  end
end
