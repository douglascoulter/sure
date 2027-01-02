require "application_system_test_case"

class AppearanceLookTest < ApplicationSystemTestCase
  test "choosing a look applies it at once" do
    sign_in users(:family_admin)
    visit settings_appearance_path

    find("input[name='user[look]'][value='banknote']").click

    assert_selector "html[data-look='banknote']"
  end
end
