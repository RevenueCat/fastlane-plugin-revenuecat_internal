require 'fastlane/action'
require 'fastlane_core/configuration/config_item'
require_relative '../helper/release_tags_helper'

module Fastlane
  module Actions
    class ReleaseTagForVersionAction < Action
      def self.run(params)
        Helper::ReleaseTagsHelper.tag_for_version(params[:version])
      end

      def self.description
        "Returns the release tag for a version: the version itself (5.7.0) in a repo that holds a single SDK, or prefixed with the SDK's folder (cordova/5.7.0) in the SDK monorepo."
      end

      def self.authors
        ["Antonio Pallares"]
      end

      def self.return_value
        "The release tag as a String"
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :version,
                                       description: "Version to release, like 5.7.0",
                                       optional: false,
                                       type: String)
        ]
      end

      def self.is_supported?(platform)
        true
      end
    end
  end
end
