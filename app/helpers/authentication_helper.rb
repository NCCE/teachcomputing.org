module AuthenticationHelper
  # Anonymised users are treated as signed out, and their session is
  # cleared so the stale ID isn't looked up again.
  def current_user
    return @current_user if defined?(@current_user)

    @current_user = User.find_by(id: session[:user_id], anonymised_at: nil)
    session.delete(:user_id) if @current_user.nil? && session[:user_id]
    @current_user
  end

  def profile_edit_url
    URI::HTTPS.build(host: Rails.application.config.stem_account_site, path: "/edit-profile").to_s
  end
end
