class UserProgrammeEnrolmentsController < ApplicationController
  include ConfirmsUnenrolment

  before_action :authenticate_user!, only: [:create]
  before_action :user_has_existing_enrolment?, only: [:create]

  def create
    enroller = Programmes::UserEnroller.new(
      user_id: current_user.id,
      programme_id: user_programme_enrolment_params[:programme_id],
      pathway_slug: user_programme_enrolment_params[:pathway_slug]
    )
    programme = Programme.find_by!(id: user_programme_enrolment_params[:programme_id])
    if enroller.call
      Achiever::FetchUsersCompletedCoursesFromAchieverJob.perform_later(current_user)
      flash[:notice] = "Congratulations, you have enrolled on our #{programme.title}"
      redirect_to programme.path
    else
      flash[:error] = "Whoops something went wrong"
      redirect_to dashboard_path
    end
  end

  def update
    user_programme_enrolment = current_user.user_programme_enrolments.find(params[:id])

    if user_programme_enrolment.update(user_programme_enrolment_update_params)
      flash[:notice] = "Successfully updated user details."
    else
      flash[:error] = "Failed to update user details."
    end

    redirect_to helpers.safe_redirect_url(request.referrer) || dashboard_path
  end

  def destroy_message_flags_primary_pathway_migrated
    enrolment = current_user
      .user_programme_enrolments
      .find_by!(programme: Programme.primary_certificate)

    unless enrolment.update(message_flags_primary_pathway_migrated: nil)
      flash[:error] = "Failed to clear information popup"
    end

    redirect_to Programme.primary_certificate.path
  end

  private

  def find_enrolment
    current_user.user_programme_enrolments.find_by(id: params[:id], programme: unenrol_programme)
  end

  def unenrol_programme
    @unenrol_programme ||= Programme.find_by!(slug: params[:slug])
  end

  def user_programme_enrolment_params
    params.require(:user_programme_enrolment).permit(:programme_id, :pathway_slug)
  end

  def user_programme_enrolment_update_params
    params.require(:user_programme_enrolment).permit(:certificate_name)
  end

  def user_has_existing_enrolment?
    enrolment = current_user.user_programme_enrolments.find_by(programme_id: user_programme_enrolment_params[:programme_id])
    return unless enrolment

    if enrolment.in_state?(:unenrolled)
      enrolment.transition_to(:enrolled)
      enrolment.update_attribute(:auto_enrolled, false)
      flash[:notice] = "Congratulations, you have enrolled on our #{enrolment.programme.title}"
    end

    redirect_to enrolment.programme.path
  end
end
