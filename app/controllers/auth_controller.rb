class AuthController < ApplicationController
  LOGIN_ERROR_MESSAGE = "Sorry, we were unable to log you in. Please try again or contact us for help.".freeze

  def callback
    auth = omniauth_params
    course_booking_uri = course_redirect_params

    if auth.info.achiever_contact_no.blank?
      Sentry.with_scope do |scope|
        scope.set_context("CustomClaim", {email: auth.info.email, auth0_id: auth.uid})
        Sentry.capture_message("User logged in with no Dynamics contact number", level: :warning)
      end
      flash[:error] = LOGIN_ERROR_MESSAGE
      return redirect_to root_path
    end

    existing_user = User.find_by(stem_achiever_contact_no: auth.info.achiever_contact_no)

    if existing_user&.anonymised?
      Sentry.capture_message("Anonymised user tried to log in", level: :warning, extra: {user_id: existing_user.id})
      flash[:error] = LOGIN_ERROR_MESSAGE
      return redirect_to root_path
    end

    user_exists = existing_user.present?
    user = User.from_auth(auth.uid, auth.credentials, auth.info)

    session[:user_id] = user.id

    if user_exists
      Achiever::FetchUsersCompletedCoursesFromAchieverJob.perform_later(user)

      flash[:notice] = "Welcome back, good to see you again!"
      redirect_to course_booking_uri || dashboard_path
    else
      flash[:notice] = "Hello and welcome to the National Centre for Computing Education"
      redirect_to course_booking_uri ? "#{course_booking_uri}?firstLogin=true" : dashboard_path(firstLogin: true)
    end
  rescue => e
    Sentry.with_scope do |scope|
      scope.set_context("CustomClaim", {
        email: auth.info.email,
        first_name: auth.info.first_name,
        last_name: auth.info.last_name,
        stem_achiever_contact_no: auth.info.achiever_contact_no,
        auth0_id: auth.uid,
        stem_user_id: auth.info.stem_user_id
      })
      Sentry.capture_exception(e)
    end

    raise e
  end

  def failure
    Sentry.capture_message(
      "Auth failure",
      extra: {error: request.env["omniauth.error"], error_type: request.env["omniauth.error.type"]}
    )
    flash[:error] = LOGIN_ERROR_MESSAGE
    redirect_to root_path
  end

  def logout
    reset_session
    redirect_to logout_url, allow_other_host: true
  end

  private

  def logout_url
    request_params = {
      returnTo: root_url
    }
    URI::HTTPS.build(host: Rails.application.config.stem_account_site, path: "/api/auth/logout", query: request_params.to_query).to_s
  end

  def omniauth_params
    request.env["omniauth.auth"]
  end

  def course_redirect_params
    helpers.safe_redirect_url(request.env["omniauth.params"]["source_uri"] || request.env["omniauth.origin"])
  end
end
