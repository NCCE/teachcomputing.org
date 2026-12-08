# Unenrol links are sent by email, so a GET only shows a confirmation page.
# The unenrol itself happens on POST, which is CSRF-protected.
#
# Including controllers define unenrol_programme, the programme being left.
# They can override find_enrolment, which finds the current user's enrolment on
# that programme, or nil (raising RecordNotFound also works).
module ConfirmsUnenrolment
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_user_and_return!, only: %i[confirm_destroy destroy]
    before_action :set_unenrollable_enrolment, only: %i[confirm_destroy destroy]
  end

  def confirm_destroy
    render "user_programme_enrolments/confirm_destroy",
      layout: "full-width",
      locals: {programme_name:, form_path: request.path}
  end

  def destroy
    @enrolment.transition_to(:unenrolled)
    flash[:notice] = "You have successfully opted out of #{programme_name}"
    redirect_to dashboard_path
  end

  private

  def find_enrolment
    current_user.user_programme_enrolments.find_by(programme: unenrol_programme)
  end

  def programme_name
    "the #{unenrol_programme.certificate_name}"
  end

  def set_unenrollable_enrolment
    @enrolment = find_enrolment
    return if @enrolment&.can_transition_to?(:unenrolled)

    flash[:notice] = if @enrolment.nil? || @enrolment.in_state?(:unenrolled)
      "You are not enrolled on #{programme_name}"
    else
      "Your enrolment on #{programme_name} can't be withdrawn at this stage"
    end
    redirect_to dashboard_path
  end
end
