require 'fastlane_core/fastlane_folder'
require 'fastlane_core/ui/ui'
require 'fastlane/action'

module Fastlane
  UI = FastlaneCore::UI unless Fastlane.const_defined?(:UI)

  module Helper
    # Release tags are named after the version (5.7.0) in a repo that holds a single SDK. In the SDK
    # monorepo, each SDK lives in its own folder and its tags are prefixed with it (cordova/5.7.0).
    class ReleaseTagsHelper
      def self.tag_prefix
        Actions.sh('git', '-C', project_folder, 'rev-parse', '--show-prefix', log: false).strip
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

      # Newest first, shaped like the commits `GitHubHelper.get_commits_since_old_version` returns.
      def self.project_folder_commits_since_tag(tag)
        folder = project_folder
        ensure_history_reaches_tag(folder, tag)
        Actions.sh('git', '-C', folder, 'log', '--format=%H%x1f%an%x1f%B%x1e', "#{tag}..HEAD", '--', '.', log: false)
               .split("\x1e")
               .map(&:strip)
               .reject(&:empty?)
               .map do |record|
                 sha, author_name, message = record.split("\x1f", 3)
                 { 'sha' => sha, 'commit' => { 'author' => { 'name' => author_name }, 'message' => message } }
               end
      end

      # git log silently lists too few commits in a shallow clone, and the whole history when the tag
      # isn't connected to HEAD.
      private_class_method def self.ensure_history_reaches_tag(folder, tag)
        if Actions.sh('git', '-C', folder, 'rev-parse', '--is-shallow-repository', log: false).strip == 'true'
          UI.user_error!("Cannot list the commits since #{tag} in a shallow clone. Fetch the full history first.")
        end

        Actions.sh('git', '-C', folder, 'merge-base', tag, 'HEAD', log: false, error_callback: lambda { |_|
          UI.user_error!("Cannot find the history between #{tag} and HEAD to list the commits since #{tag}.")
        })
      end

      private_class_method def self.project_folder
        fastlane_folder = FastlaneCore::FastlaneFolder.path
        UI.user_error!("Cannot find the fastlane folder from #{Dir.pwd} to tell which SDK's release tags to read") if fastlane_folder.nil?

        File.expand_path('..', fastlane_folder)
      end
    end
  end
end
