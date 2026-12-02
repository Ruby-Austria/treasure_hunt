require "test_helper"

# Capybara 3.40 (the latest release) resets a Chrome session with
# Storage.clearDataForOrigin(origin: "*"), which current Chrome rejects as
# "* is not a valid URL". The reset then fails, and the next test starts still
# signed in. Clear cookies through the Network domain instead, and local storage
# for the test server's own origin.
module ChromeResetWithoutWildcardOrigin
  private

  def execute_cdp(cmd, params = {})
    return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super("Network.clearBrowserCookies")
    origin = Capybara.current_session.server&.base_url
    super("Storage.clearDataForOrigin", origin: origin, storageTypes: "local_storage") if origin
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWithoutWildcardOrigin)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ] do |driver_option|
    driver_option.add_argument("--no-sandbox")
    driver_option.add_argument("--disable-dev-shm-usage")
    driver_option.add_argument("--disable-gpu")
    # Chrome flags the fixture password as breached after a successful login; its
    # warning dialog then swallows the keystrokes of the next test's login form.
    driver_option.add_preference("profile.password_manager_leak_detection", false)
  end
end
