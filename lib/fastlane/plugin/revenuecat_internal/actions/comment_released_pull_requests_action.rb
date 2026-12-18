require 'fastlane/action'
require 'fastlane_core/configuration/config_item'
require 'fastlane_core/ui/ui'
require_relative '../helper/github_helper'
require_relative '../helper/release_tags_helper'
require_relative '../helper/versioning_helper'

module Fastlane
  module Actions
    class CommentReleasedPullRequestsAction < Action
      def self.run(params)
        version = params[:version]
        repo_name = params[:repo_name]
        github_token = params[:github_token]
        tag = Helper::ReleaseTagsHelper.tag_for_version(version)
        marker = "<!-- released-in: #{tag} -->"
        body = "Released in [#{tag}](https://github.com/RevenueCat/#{params[:public_repo_name]}/releases/tag/#{version})\n#{marker}"
        head_sha, tag_sha = Actions.sh('git', 'rev-parse', 'HEAD', "#{tag}^{commit}", log: false).split
        UI.user_error!("Check out #{tag} first: the release's PRs are read from the commits up to HEAD.") unless head_sha == tag_sha

        Helper::VersioningHelper.released_pull_request_numbers(repo_name, github_token, params[:github_rate_limit], version).each do |pr_number|
          comments_path = "/repos/RevenueCat/#{repo_name}/issues/#{pr_number}/comments"
          if params[:dry_run]
            UI.message("Would comment #{tag} on ##{pr_number}")
          elsif already_commented?(comments_path, marker, github_token)
            UI.message("##{pr_number} already has the #{tag} comment")
          else
            Helper::GitHubHelper.github_api_call_with_retry(server_url: 'https://api.github.com', http_method: 'POST', path: comments_path,
                                                            body: { body: body }, api_token: github_token)
            UI.message("Commented #{tag} on ##{pr_number}")
          end
        end
      end

      private_class_method def self.already_commented?(comments_path, marker, github_token)
        (1..).each do |page|
          comments = Helper::GitHubHelper.github_api_call_with_retry(server_url: 'https://api.github.com', http_method: 'GET',
                                                                     path: "#{comments_path}?per_page=100&page=#{page}", api_token: github_token)[:json]
          return true if comments.any? { |comment| comment['body'].to_s.include?(marker) }
          return false if comments.size < 100
        end
      end

      def self.description
        "Comments the release on every PR it includes, using the PRs its changelog attributes the release's commits to. Run it from a checkout of the release tag"
      end

      def self.authors
        ["Álvaro Brey"]
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :version,
                                       description: "Version that was released",
                                       optional: false,
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :repo_name,
                                       env_name: "RC_INTERNAL_REPO_NAME",
                                       description: "Name of the repo the PRs were merged in",
                                       optional: false,
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :public_repo_name,
                                       description: "Name of the repo holding the GitHub release",
                                       optional: false,
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :github_token,
                                       env_name: "GITHUB_TOKEN",
                                       description: "GitHub token to read the PRs and comment on them",
                                       optional: false,
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :github_rate_limit,
                                       env_name: "RC_INTERNAL_GITHUB_RATE_LIMIT_SLEEP",
                                       description: "Seconds to sleep between GitHub requests when looking up the PRs",
                                       optional: true,
                                       default_value: 0,
                                       type: Integer),
          FastlaneCore::ConfigItem.new(key: :dry_run,
                                       description: "Only print the PRs that would get the comment",
                                       optional: true,
                                       default_value: false,
                                       is_string: false)
        ]
      end

      def self.is_supported?(platform)
        true
      end
    end
  end
end
