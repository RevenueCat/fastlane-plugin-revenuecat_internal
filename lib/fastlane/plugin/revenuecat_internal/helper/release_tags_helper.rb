require 'fastlane_core/fastlane_folder'
require 'fastlane/action'

module Fastlane
  module Helper
    # Release tags are named after the version (5.7.0) in a repo that holds a single SDK. In the SDK
    # monorepo, each SDK lives in its own folder and its tags are prefixed with it (cordova/5.7.0).
    class ReleaseTagsHelper
      def self.tag_prefix
        Actions.sh('git', 'rev-parse', '--show-prefix', log: false, chdir: project_folder).strip
      end

      def self.versions
        prefix = tag_prefix
        Actions.sh('git', 'tag', '--list', "#{prefix}*", log: false)
               .split("\n")
               .map { |tag| tag.strip.delete_prefix(prefix) }
      end

      def self.tag_for_version(version)
        "#{tag_prefix}#{version}"
      end

      private_class_method def self.project_folder
        fastlane_folder = FastlaneCore::FastlaneFolder.path
        fastlane_folder ? File.expand_path('..', fastlane_folder) : Dir.pwd
      end
    end
  end
end
