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

      # Newest first, shaped like the commits of GitHub's compare API.
      def self.project_folder_commits_since_tag(tag)
        Actions.sh('git', 'log', '--format=%H%x1f%an%x1f%B%x1e', "#{tag}..HEAD", '--', '.', log: false, chdir: project_folder)
               .split("\x1e")
               .map(&:strip)
               .reject(&:empty?)
               .map do |record|
                 sha, author_name, message = record.split("\x1f", 3)
                 { 'sha' => sha, 'commit' => { 'author' => { 'name' => author_name }, 'message' => message } }
               end
      end

      private_class_method def self.project_folder
        fastlane_folder = FastlaneCore::FastlaneFolder.path
        fastlane_folder ? File.expand_path('..', fastlane_folder) : Dir.pwd
      end
    end
  end
end
