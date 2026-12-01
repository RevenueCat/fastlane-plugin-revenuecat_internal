require 'fastlane/action'
require 'fastlane_core/configuration/config_item'
require 'fastlane_core/ui/ui'

module Fastlane
  UI = FastlaneCore::UI unless Fastlane.const_defined?(:UI)

  module Actions
    class CurrentRepoNameAction < Action
      ORIGIN_URL = %r{github\.com[:/]RevenueCat/(?<repo_name>[\w.-]+?)(?:\.git)?/?\z}i

      def self.run(params)
        origin_url = Actions.sh('git', 'remote', 'get-url', 'origin', log: false, error_callback: lambda { |_|
          UI.user_error!("Cannot read the origin remote to tell which RevenueCat repo this is.")
        }).strip

        match = origin_url.match(ORIGIN_URL)
        UI.user_error!("The origin remote #{origin_url} isn't a RevenueCat repo on GitHub.") if match.nil?

        match[:repo_name]
      end

      def self.description
        "Returns the name of the RevenueCat repo the origin remote points to, e.g. purchases-ios_internal, or purchases in the SDK monorepo."
      end

      def self.authors
        ["Antonio Pallares"]
      end

      def self.return_value
        "The repo name as a String"
      end

      def self.available_options
        []
      end

      def self.is_supported?(platform)
        true
      end
    end
  end
end
