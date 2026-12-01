require 'fastlane/action'
require 'fastlane_core/configuration/config_item'
require_relative '../helper/release_tags_helper'

module Fastlane
  module Actions
    class CreateReleaseTagAction < Action
      def self.run(params)
        tag = Helper::ReleaseTagsHelper.tag_for_version(params[:version])
        UI.user_error!("git tag #{tag} already exists!") if other_action.git_tag_exists(tag: tag, remote: true, remote_name: 'origin')

        other_action.add_git_tag(tag: tag)
        other_action.push_git_tags(tag: tag)
        tag
      end

      def self.description
        "Tags the current commit as the release of a version and pushes the tag to origin. The tag is the version itself (5.7.0) in a repo that holds a single SDK, or prefixed with the SDK's folder (cordova/5.7.0) in the SDK monorepo. Fails if the tag already exists on origin."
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
