# Capybara 3.40.0 clears browser data for the origin "*" after each browser spec, which Chrome 158+ rejects.
# Delete this file once we're on a Capybara release that includes https://github.com/teamcapybara/capybara/pull/2868
if Gem.loaded_specs["capybara"].version <= Gem::Version.new("3.40.0")
  module CapybaraChromeResetPatch
    private

    def execute_cdp(cmd, params = {})
      return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

      super("Network.clearBrowserCookies")
      super(cmd, params.merge(origin: Capybara.current_session.server.base_url))
    end
  end

  Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeResetPatch)
end
