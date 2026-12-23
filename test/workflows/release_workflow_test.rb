require "test_helper"
require "open3"
require "tmpdir"
require "yaml"

class ReleaseWorkflowTest < ActiveSupport::TestCase
  setup do
    skip "Release shell steps target Linux runners" unless RUBY_PLATFORM.include?("linux")
  end

  test "chart-only release requires an existing image instead of development defaults" do
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "charts/sure"))
      FileUtils.cp(Rails.root.join("charts/sure/Chart.yaml"), File.join(dir, "charts/sure/Chart.yaml"))
      script = YAML.load_file(Rails.root.join(".github/workflows/chart-release.yml"))
        .fetch("jobs").fetch("prepare_release").fetch("steps").find { |step| step["id"] == "tag" }.fetch("run")
      output_file = File.join(dir, "output")
      env = { "GITHUB_EVENT_NAME" => "push", "GITHUB_REF_NAME" => "chart-v2026.11.2",
        "GITHUB_OUTPUT" => output_file, "APP_VERSION_INPUT" => "" }
      output, status = Open3.capture2e(env, "bash", "-c", script, chdir: dir)
      assert_not status.success?
      assert_includes output, "Select an existing immutable"
      env["APP_VERSION_INPUT"] = "2026.11.1-alpha"
      output, status = Open3.capture2e(env, "bash", "-c", script, chdir: dir)
      assert status.success?, output
      assert_includes File.read(output_file), "app_version=2026.11.1-alpha"
      assert_includes File.read(output_file), "chart_version=2026.11.2"
    end
  end
end
