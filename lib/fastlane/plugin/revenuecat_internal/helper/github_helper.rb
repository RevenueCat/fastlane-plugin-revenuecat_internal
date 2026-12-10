require 'fastlane_core/ui/ui'
require 'fastlane/action'
require 'fastlane/actions/github_api'
require 'fastlane/actions/last_git_commit'
require 'fastlane/actions/slack'
require 'uri'

module Fastlane
  UI = FastlaneCore::UI unless Fastlane.const_defined?(:UI)

  module Helper
    class GitHubHelper # rubocop:disable Metrics/ClassLength
      SUPPORTED_PR_LABELS = (%w[breaking build ci docs feat fix perf revenuecatui refactor style test next_release dependencies phc_dependencies force_minor force_patch revenuecatui changelog_ignore].map { |label| "pr:#{label}" }).to_set
      MIRRORED_PR_REFERENCE = %r{\(RevenueCat/(?<repo_name>[\w.-]+)#(?<pr_number>\d+)\)\s*\z}
      MIRRORED_ORIGIN_SHA = /^GitOrigin-RevId: (?<sha>[0-9a-f]{40})$/

      # Commits mirrored into the SDK monorepo by Copybara keep the PR of the repo they come from in
      # their subject, (RevenueCat/<repo_name>#<number>), and that repo's commit in a GitOrigin-RevId trailer.
      def self.mirrored_pr_reference(commit_message)
        subject_match = commit_message.to_s.lines.first.to_s.strip.match(MIRRORED_PR_REFERENCE)
        origin_match = commit_message.to_s.match(MIRRORED_ORIGIN_SHA)
        return nil unless subject_match && origin_match

        { repo_name: subject_match[:repo_name], pr_number: subject_match[:pr_number].to_i, origin_sha: origin_match[:sha] }
      end

      # The PR's base branch isn't checked: a PR from a stack targets the branch below it, and merging
      # as the GitOrigin-RevId commit already proves it put that commit on the mirrored branch.
      def self.get_mirrored_pr_items(mirrored_pr_reference, github_token, rate_limit_sleep)
        return [] if github_token.nil? || github_token.empty?

        repo_name = mirrored_pr_reference[:repo_name]
        pr_number = mirrored_pr_reference[:pr_number]
        sleep(rate_limit_sleep) if rate_limit_sleep > 0
        begin
          pr_resp = github_api_call_with_retry(server_url: 'https://api.github.com',
                                               path: "/repos/RevenueCat/#{repo_name}/pulls/#{pr_number}",
                                               http_method: 'GET',
                                               body: {},
                                               api_token: github_token)
        rescue StandardError => e
          UI.user_error!("Cannot read RevenueCat/#{repo_name}##{pr_number}, the PR a mirrored commit comes from. Check that the GitHub token can read #{repo_name}.\n#{e.message}")
        end

        pr = JSON.parse(pr_resp[:body])
        return [pr] if pr["merged_at"] && pr["merge_commit_sha"] == mirrored_pr_reference[:origin_sha]

        UI.important("RevenueCat/#{repo_name}##{pr_number} wasn't merged as #{mirrored_pr_reference[:origin_sha]}. Looking up the commit's PR in this repo instead.")
        []
      end

      def self.github_api_call_with_retry(max_retries: 3, **api_params)
        retries = 0
        # Without a handler, fastlane logs the request headers, Authorization included.
        error_handlers = { '*' => redacted_error_handler(api_params) }.merge(api_params[:error_handlers] || {})

        loop do
          return Actions::GithubApiAction.run(**api_params, error_handlers: error_handlers)
        rescue StandardError => e
          # Check if it's a rate limit error
          if e.message.include?('403') && e.message.include?('rate limit')
            retries += 1
            if retries <= max_retries
              wait_time = (2**(retries - 1)) * 60 # Exponential backoff: 60s, 120s, 240s
              UI.important("GitHub rate limit hit (403). Retry #{retries}/#{max_retries} after #{wait_time} seconds...")
              sleep(wait_time)
              next
            else
              UI.user_error!("GitHub rate limit exceeded and max retries (#{max_retries}) reached. Please wait and try again later.")
            end
          else
            # Re-raise non-rate-limit errors immediately
            raise e
          end
        end
      end

      private_class_method def self.redacted_error_handler(api_params)
        http_method = (api_params[:http_method] || 'GET').to_s.upcase
        url = api_params[:url] || "#{api_params[:server_url]}#{api_params[:path]}"
        proc do |result|
          UI.error("GitHub request failed: #{http_method} #{url}")
          UI.user_error!("GitHub responded with #{result[:status]}\n---\n#{result[:body]}")
        end
      end

      # Resolves the pull request that put +sha+ on +base_branch+, in three steps:
      #
      #   1. The search API, scoped to PRs targeting +base_branch+. When it returns
      #      several candidates they are narrowed down by `merge_commit_sha`.
      #   2. The commit's associated PRs, which also covers PRs that targeted another
      #      branch, such as the ones in a stack.
      #   3. Only when +fallback_commit_message+ is a non-nil string: the PR number
      #      parsed out of that message, fetched directly. Pass nil to opt out.
      def self.get_pr_resp_items_for_sha(sha, github_token, rate_limit_sleep, repo_name, base_branch, fallback_commit_message: nil)
        if github_token.nil? || github_token.empty?
          UI.important("No GitHub token provided, skipping PR lookup for SHA: #{sha}")
          return []
        end

        if rate_limit_sleep > 0
          UI.message("Sleeping #{rate_limit_sleep} second(s) to avoid rate limit 🐌")
          sleep(rate_limit_sleep)
        end

        if base_branch.to_s.strip.empty?
          UI.important("No base branch provided for PR search of SHA #{sha}; relying on the `SHA:` qualifier alone, which may match stacked PRs that contain the commit.")
        end

        # Get pull request associated with commit via search API
        pr_resp = github_api_call_with_retry(server_url: 'https://api.github.com',
                                             path: "/search/issues?q=repo:RevenueCat/#{repo_name}+is:pr+base:#{base_branch}+SHA:#{sha}",
                                             http_method: 'GET',
                                             body: {},
                                             api_token: github_token)
        body = JSON.parse(pr_resp[:body])
        items = body["items"]

        return items if items.size == 1
        return disambiguate_pr_items_by_merge_commit_sha(items, sha, github_token, rate_limit_sleep, repo_name) if items.size > 1

        associated_items = lookup_pr_by_commit_association(sha, github_token, rate_limit_sleep, repo_name)
        return associated_items unless associated_items.empty?

        attempt_pr_lookup_from_commit_message(sha, fallback_commit_message, github_token, rate_limit_sleep, repo_name, base_branch)
      end

      SQUASH_PR_SUFFIX = / \(#(?<number>[1-9][0-9]*)\)\z/
      CHANGELOG_COMMIT_SHA = /\A[0-9a-f]{40}\z/

      def self.verified_changelog_pr(pull_request, sha, repository, github_token)
        return unless pull_request

        number = pull_request['number']
        candidate = pull_request
        candidate = fetch_changelog_pr(repository, number, github_token) unless candidate['merge_commit_sha']
        if candidate && candidate['number'] == number && candidate['merged_at'] && sha && candidate['merge_commit_sha'] == sha
          return candidate
        end

        UI.important("Could not verify #{repository}##{number} for source commit #{sha}. Continuing without its PR links.")
        nil
      end

      def self.recover_changelog_pr(title, sha, repository, base_branch, github_token)
        reference = SQUASH_PR_SUFFIX.match(title)
        return unless reference

        number = reference[:number].to_i
        pull_request = fetch_changelog_pr(repository, number, github_token)
        return unless changelog_pr_on_branch?(pull_request, number, base_branch)
        return unless changelog_pr_metadata?(pull_request)

        merge_sha = pull_request['merge_commit_sha']
        return pull_request if merge_sha == sha
        return unless pull_request['title'] == reference.pre_match

        pull_request if rewritten_changelog_commit?(sha, merge_sha, repository, github_token)
      rescue TypeError
        nil
      end

      private_class_method def self.changelog_pr_on_branch?(pull_request, number, base_branch)
        pull_request && pull_request['number'] == number && pull_request['merged_at'] && pull_request.dig('base', 'ref') == base_branch
      end

      private_class_method def self.changelog_pr_metadata?(pull_request)
        return false unless pull_request['title'].kind_of?(String) && pull_request.dig('user', 'login').kind_of?(String)

        labels = pull_request['labels']
        labels.kind_of?(Array) && labels.all? { |label| label.kind_of?(Hash) && label['name'].kind_of?(String) }
      end

      private_class_method def self.rewritten_changelog_commit?(sha, merge_sha, repository, github_token)
        return false unless CHANGELOG_COMMIT_SHA.match?(sha) && CHANGELOG_COMMIT_SHA.match?(merge_sha)

        source = changelog_commit_details(sha, repository, github_token)
        source && source == changelog_commit_details(merge_sha, repository, github_token)
      end

      private_class_method def self.changelog_commit_details(sha, repository, github_token)
        commit = fetch_changelog_resource("/repos/#{repository}/commits/#{sha}", github_token)
        return unless commit && commit['sha'] == sha

        files = changelog_commit_diff(commit['files'])
        metadata = changelog_commit_metadata(commit)
        [metadata, files] if metadata && files
      end

      private_class_method def self.changelog_commit_metadata(commit)
        parents = commit['parents']
        return unless parents.kind_of?(Array) && parents.one?

        metadata = commit['commit']
        return unless metadata.kind_of?(Hash) && commit['stats'].kind_of?(Hash)
        return unless metadata['author'].kind_of?(Hash) && metadata['message'].kind_of?(String)

        [metadata['author'], metadata['message'], commit['stats']]
      end

      private_class_method def self.changelog_commit_diff(files)
        # GitHub paginates commits with more than 300 changed files. Require a
        # complete, non-empty text diff before accepting a rewritten SHA.
        return unless files.kind_of?(Array) && files.size.between?(1, 299)
        return unless files.all? { |file| changelog_file_diff?(file) }

        files.sort_by { |file| file['filename'] }.map { |file| file.slice('filename', 'previous_filename', 'status', 'sha', 'patch') }
      end

      private_class_method def self.changelog_file_diff?(file)
        return false unless file.kind_of?(Hash) && CHANGELOG_COMMIT_SHA.match?(file['sha'].to_s)

        file['filename'].kind_of?(String) && file['status'].kind_of?(String) && file['patch'].kind_of?(String) && !file['patch'].empty?
      end

      private_class_method def self.fetch_changelog_pr(repository, number, github_token)
        return unless number.kind_of?(Integer) && number.positive? && !github_token.to_s.empty?

        fetch_changelog_resource("/repos/#{repository}/pulls/#{number}", github_token)
      end

      private_class_method def self.fetch_changelog_resource(path, github_token)
        response = github_api_call_with_retry(server_url: 'https://api.github.com',
                                              path: path,
                                              http_method: 'GET',
                                              body: {},
                                              api_token: github_token,
                                              max_retries: 0,
                                              error_handlers: { '*' => proc {} })
        candidate = JSON.parse(response[:body])
        candidate if candidate.kind_of?(Hash)
      rescue StandardError
        nil
      end

      # The `base:` qualifier in the search above only finds PRs opened directly
      # against +base_branch+. Stacked pull requests target the branch below them in
      # the stack, so merging a stack lands one squashed commit per PR on the base
      # branch while none of those PRs are visible to a `base:`-scoped search.
      #
      # `GET /repos/{owner}/{repo}/commits/{sha}/pulls` lists PRs associated with a
      # commit no matter what they targeted. Keeping only merged PRs whose
      # `merge_commit_sha` is the commit itself preserves the guarantee the `base:`
      # filter provided: the commit reached the released branch because that PR merged.
      private_class_method def self.lookup_pr_by_commit_association(sha, github_token, rate_limit_sleep, repo_name)
        prs = fetch_prs_associated_with_commit(sha, github_token, rate_limit_sleep, repo_name)
        # The endpoint also lists PRs that merely contain the commit, so keep only
        # the PR GitHub merged as this exact commit.
        matches = prs.select { |pr| pr["merged_at"] && pr["merge_commit_sha"] == sha }

        if matches.size == 1
          matched_pr = matches.first
          UI.message("Attributed #{sha} to PR ##{matched_pr['number']} (merged into #{matched_pr.dig('base', 'ref')}).")
          return matches
        end

        unless matches.empty?
          pr_numbers = matches.map { |pr| "##{pr['number']}" }.join(', ')
          UI.important("#{matches.size} merged PRs (#{pr_numbers}) claim #{sha} as their merge commit; cannot attribute it.")
        end
        []
      end

      private_class_method def self.fetch_prs_associated_with_commit(sha, github_token, rate_limit_sleep, repo_name)
        if rate_limit_sleep > 0
          sleep(rate_limit_sleep)
        end

        UI.message("Search API found no PR for #{sha}. Looking up PRs associated with the commit.")

        resp = github_api_call_with_retry(server_url: 'https://api.github.com',
                                          path: "/repos/RevenueCat/#{repo_name}/commits/#{sha}/pulls",
                                          http_method: 'GET',
                                          body: {},
                                          api_token: github_token)
        prs = JSON.parse(resp[:body])
        prs.kind_of?(Array) ? prs : []
      rescue StandardError => e
        UI.important("Failed to look up PRs associated with #{sha}: #{e.message}")
        []
      end

      # Fallback: extract PR number from commit message and fetch directly.
      # Squash-merge commits contain the PR number as "(#1234)" in the first line.
      # External contributor PRs have two: "...original (#111) by @user (#222)" —
      # the last one is the merged PR.
      #
      # This fallback assumes squash-merge workflows. For rebase-and-merge, individual
      # commits don't get "(#N)" appended, so the regex no-ops before reaching the
      # REST call. For true merge commits, the merge commit does contain "(#N)" and
      # its SHA matches merge_commit_sha, so the fallback works there too.
      private_class_method def self.attempt_pr_lookup_from_commit_message(sha, fallback_commit_message, github_token, rate_limit_sleep, repo_name, base_branch)
        return [] unless fallback_commit_message

        pr_number = extract_pr_number_from_commit_message(fallback_commit_message)
        return [] unless pr_number

        if rate_limit_sleep > 0
          sleep(rate_limit_sleep)
        end

        UI.message("Search API returned no results for #{sha}. Falling back to direct PR ##{pr_number} lookup.")
        fetch_pr_by_number(pr_number, github_token, repo_name, expected_base: base_branch, expected_sha: sha)
      end

      # GitHub's `SHA:<sha>` PR-search qualifier matches any PR whose branch contains
      # the commit, not just the PR that introduced it. Stacked PRs that brought the
      # base branch into their head therefore appear as spurious matches.
      #
      # When the search returns multiple PRs for the same SHA, we disambiguate by
      # fetching each candidate's `merge_commit_sha`, which is the commit GitHub
      # leaves on the base branch when the PR merges:
      #   - squash merge → the squashed commit pushed to the base ref
      #   - merge commit → the merge commit itself
      #   - rebase merge → the tip commit after the rebase
      # In all three cases, the originating PR's `merge_commit_sha` equals the SHA
      # that ends up in `git log <prev_tag>..<new_tag>` on the base branch, so it is
      # the unambiguous attribution signal.
      #
      # If exactly one candidate matches, only that PR is returned. If zero or more
      # than one match, the original list is returned unchanged so the caller can
      # decide how to handle the ambiguity (typically: error out).
      private_class_method def self.disambiguate_pr_items_by_merge_commit_sha(items, sha, github_token, rate_limit_sleep, repo_name)
        pr_numbers = items.map { |item| "##{item['number']}" }.join(', ')
        UI.message("Search API returned #{items.size} PRs (#{pr_numbers}) for #{sha}; disambiguating by merge_commit_sha.")

        matches = items.select do |item|
          pr_number = item["number"]
          if rate_limit_sleep > 0
            sleep(rate_limit_sleep)
          end

          begin
            detail_resp = github_api_call_with_retry(server_url: 'https://api.github.com',
                                                     path: "/repos/RevenueCat/#{repo_name}/pulls/#{pr_number}",
                                                     http_method: 'GET',
                                                     body: {},
                                                     api_token: github_token)
            detail = JSON.parse(detail_resp[:body])
            detail["merge_commit_sha"] == sha
          rescue StandardError => e
            UI.important("Failed to fetch PR ##{pr_number} for disambiguation: #{e.message}")
            false
          end
        end

        return matches if matches.size == 1

        UI.important("Could not disambiguate #{items.size} PRs for #{sha} via merge_commit_sha (#{matches.size} candidate(s) matched).")
        items
      end

      private_class_method def self.extract_pr_number_from_commit_message(commit_message)
        return nil if commit_message.nil?

        first_line = commit_message.split("\n").first
        matches = first_line&.scan(/\(#(\d+)\)/)
        return nil if matches.nil? || matches.empty?

        matches.last.first.to_i
      end

      private_class_method def self.fetch_pr_by_number(pr_number, github_token, repo_name, expected_base:, expected_sha:)
        pr_resp = github_api_call_with_retry(server_url: 'https://api.github.com',
                                             path: "/repos/RevenueCat/#{repo_name}/pulls/#{pr_number}",
                                             http_method: 'GET',
                                             body: {},
                                             api_token: github_token)
        pr = JSON.parse(pr_resp[:body])

        unless pr["merged_at"]
          UI.important("PR ##{pr_number} was never merged, skipping.")
          return []
        end

        if pr.dig("base", "ref") != expected_base
          UI.important("PR ##{pr_number} targets #{pr.dig('base', 'ref')}, not #{expected_base}. Skipping.")
          return []
        end

        # This check assumes squash merges where the commit on the base branch IS the
        # merge_commit_sha. For rebase-and-merge this would reject every commit except
        # the last one, but those commits won't have "(#N)" in their message so the
        # regex already returns nil above. If a future repo uses a non-squash workflow
        # and hits this path, this is the line to revisit.
        if pr["merge_commit_sha"] != expected_sha
          UI.important("PR ##{pr_number} merge SHA #{pr['merge_commit_sha']} does not match commit #{expected_sha}. Skipping.")
          return []
        end

        [pr]
      rescue StandardError => e
        UI.important("Failed to fetch PR ##{pr_number} directly: #{e.message}")
        []
      end

      def self.check_authentication_and_rate_limits(github_token)
        if github_token.nil? || github_token.empty?
          UI.message("No GitHub token provided - requests will be unauthenticated (60 req/hour)")
          return { authenticated: false, primary_limit: 60 }
        end

        begin
          # Get rate limit status (doesn't count against rate limit)
          response = github_api_call_with_retry(
            server_url: 'https://api.github.com',
            path: '/rate_limit',
            http_method: 'GET',
            api_token: github_token
          )

          rate_data = JSON.parse(response[:body].force_encoding('UTF-8'))
          core_remaining = rate_data.dig('resources', 'core', 'remaining') || 0
          core_limit = rate_data.dig('resources', 'core', 'limit') || 0

          UI.message("GitHub rate limit: #{core_remaining}/#{core_limit} remaining")

          return { authenticated: core_limit > 60, rate_limit_remaining: core_remaining }
        rescue StandardError => e
          UI.message("Could not check rate limits: #{e.message}")
          return { authenticated: false, error: e.message }
        end
      end

      def self.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
        match = pr_url.match(%r{github\.com/([^/]+)/([^/]+)/pull/(\d+)})
        UI.user_error!("Could not parse PR URL: #{pr_url}") unless match

        owner = match[1]
        repo = match[2]
        pr_number = match[3]

        reviews = get_pr_reviews(owner, repo, pr_number, github_token)

        # Build the latest decisive review state per user.
        # COMMENTED reviews don't change the approval/rejection state,
        # so only APPROVED, CHANGES_REQUESTED, and DISMISSED are considered.
        decisive_states = %w[APPROVED CHANGES_REQUESTED DISMISSED].to_set
        write_permissions = %w[admin maintain write].to_set

        latest_reviews = {}
        reviews.each do |review|
          username = review.dig('user', 'login')
          state = review['state']
          next if username.nil?
          next unless decisive_states.include?(state)

          latest_reviews[username] = review
        end

        latest_reviews.each do |username, review|
          next unless review['state'] == 'APPROVED'

          permission_resp = get_collaborator_permission(owner, repo, username, github_token)
          permission = permission_resp['permission']

          if write_permissions.include?(permission)
            UI.success("PR approved by #{username} who has '#{permission}' permission")
            return true
          end
        end

        UI.important("No approval found from an organization member with write permissions")
        false
      end

      # Fetches up to 100 reviews (the GitHub API maximum per page).
      # PRs with more than 100 review entries are extremely rare in practice,
      # so we don't paginate beyond the first page.
      private_class_method def self.get_pr_reviews(owner, repo, pr_number, github_token)
        response = github_api_call_with_retry(
          server_url: 'https://api.github.com',
          path: "/repos/#{owner}/#{repo}/pulls/#{pr_number}/reviews?per_page=100",
          http_method: 'GET',
          api_token: github_token
        )
        JSON.parse(response[:body])
      end

      private_class_method def self.get_collaborator_permission(owner, repo, username, github_token)
        response = github_api_call_with_retry(
          server_url: 'https://api.github.com',
          path: "/repos/#{owner}/#{repo}/collaborators/#{username}/permission",
          http_method: 'GET',
          api_token: github_token
        )
        JSON.parse(response[:body])
      rescue StandardError => e
        UI.message("Could not determine permissions for #{username}: #{e.message}")
        { 'permission' => 'none' }
      end

      def self.get_commits_since_old_version(github_token, old_tag, repo_name)
        commit_head = Actions::LastGitCommitAction.run({})
        path = "/repos/RevenueCat/#{repo_name}/compare/#{old_tag}...#{commit_head[:commit_hash]}"

        # Get all commits from previous version (tag) to HEAD
        resp = github_api_call_with_retry(server_url: 'https://api.github.com',
                                          path: path,
                                          http_method: 'GET',
                                          body: {},
                                          api_token: github_token)
        body = JSON.parse(resp[:body])
        commits = body["commits"].reverse

        return commits
      end

      def self.get_releases_between_tags(github_token, start_tag_version, end_tag_version, repo_name)
        start_tag = Gem::Version.new(start_tag_version)
        end_tag = Gem::Version.new(end_tag_version)

        response = github_api_call_with_retry(
          server_url: "https://api.github.com",
          http_method: 'GET',
          path: "repos/RevenueCat/#{repo_name}/releases?per_page=50",
          error_handlers: {
            404 => proc do |result|
              UI.user_error!("Repository #{repo_name} cannot be found, please double check its name and that you provided a valid API token (if it's a private repository).")
            end,
            401 => proc do |result|
              UI.user_error!("You are not authorized to access #{repo_name}, please make sure you provided a valid API token.")
            end,
            '*' => proc do |result|
              UI.user_error!("GitHub responded with #{result[:status]}:#{result[:body]}")
            end
          },
          api_token: github_token
        )

        all_releases = JSON.parse(response[:body])

        # Filters releases between tags. Drafts and prereleases are excluded.
        all_releases.select do |release|
          next false if release["draft"] || release["prerelease"]

          version = Gem::Version.new(release["tag_name"])
          start_tag < version && version <= end_tag
        end
      end

      # This is a temporary workaround as the fastlane action does not support the `make_latest` parameter
      # Forked from: https://github.com/fastlane/fastlane/blob/master/fastlane/lib/fastlane/actions/set_github_release.rb
      def self.create_github_release(params)
        UI.important("Creating release of #{params[:repository_name]} on tag \"#{params[:tag_name]}\" with name \"#{params[:name]}\".")

        repo_name = params[:repository_name]
        api_token = params[:api_token]
        server_url = params[:server_url]
        tag_name = params[:tag_name]
        assets = params[:upload_assets].to_a

        payload = {
          'tag_name' => params[:tag_name],
          # Immutable releases reject asset uploads once published, so assets go to a draft first.
          'draft' => !!params[:is_draft] || !assets.empty?,
          'prerelease' => !!params[:is_prerelease],
          'generate_release_notes' => !!params[:is_generate_release_notes],
          'make_latest' => (!!params[:make_latest]).to_s
        }
        payload['name'] = params[:name] if params[:name]
        payload['body'] = params[:description] if params[:description]
        target_commitish = commitish_for_new_tag(params[:commitish], repo_name, tag_name, api_token, server_url)
        payload['target_commitish'] = target_commitish if target_commitish

        response = github_api_call_with_retry(
          server_url: server_url,
          api_token: api_token,
          http_method: 'POST',
          path: "repos/#{repo_name}/releases",
          body: payload,
          error_handlers: {
            422 => proc do |result|
              ensure_release_already_exists(result[:body], tag_name)
              return nil
            end,
            404 => proc do |result|
              UI.error(result[:body])
              UI.user_error!("Repository #{repo_name} cannot be found, please double check its name and that you provided a valid API token")
            end,
            401 => proc do |result|
              UI.error(result[:body])
              UI.user_error!("You are not authorized to access #{repo_name}, please make sure you provided a valid API token")
            end,
            '*' => proc do |result|
              UI.user_error!("GitHub responded with #{result[:status]}:#{result[:body]}")
            end
          }
        )

        json = JSON.parse(response[:body])
        html_url = json['html_url']

        UI.success("Successfully created release at tag \"#{tag_name}\" on GitHub")
        UI.important("See release at \"#{html_url}\"")

        unless assets.empty?
          UI.important("Uploading assets #{assets}.")
          upload_assets(assets, json['upload_url'], api_token)
          UI.success("Successfully uploaded assets #{assets} to release \"#{html_url}\"")
          json = publish_draft_release(json['url'], payload['make_latest'], api_token) unless params[:is_draft]
        end

        json || response[:body]
      end

      def self.tag_exists?(repo_name, tag_name, api_token, server_url)
        response = github_api_call_with_retry(
          server_url: server_url,
          api_token: api_token,
          http_method: 'GET',
          path: "repos/#{repo_name}/git/ref/tags/#{tag_name}",
          error_handlers: { 404 => proc {} }
        )
        response[:status] == 200
      end

      # GitHub releases an existing tag wherever it points, but still rejects a commitish the repository doesn't
      # have, like the internal commit of a tag that Copybara exported as another commit.
      private_class_method def self.commitish_for_new_tag(commitish, repo_name, tag_name, api_token, server_url)
        commitish unless commitish.nil? || tag_exists?(repo_name, tag_name, api_token, server_url)
      end

      private_class_method def self.ensure_release_already_exists(body, tag_name)
        UI.error(body)
        UI.user_error!("GitHub could not create the release on tag #{tag_name}") unless release_already_exists?(body)
        UI.error("Release on tag #{tag_name} already exists!")
      end

      private_class_method def self.release_already_exists?(body)
        errors = JSON.parse(body)['errors'] || []
        errors.any? { |error| error['code'] == 'already_exists' && error['field'] == 'tag_name' }
      rescue JSON::ParserError
        false
      end

      def self.publish_draft_release(release_url, make_latest, api_token)
        response = github_api_call_with_retry(
          api_token: api_token,
          http_method: 'PATCH',
          url: release_url,
          body: { 'draft' => false, 'make_latest' => make_latest }
        )
        json = JSON.parse(response[:body])
        UI.success("Published release at \"#{json['html_url']}\"")
        json
      end

      def self.upload_assets(assets, upload_url_template, api_token)
        require 'addressable/template'

        assets.each do |asset_path|
          absolute_path = File.absolute_path(asset_path)
          UI.user_error!("Asset #{absolute_path} doesn't exist") unless File.exist?(absolute_path)

          if File.directory?(absolute_path)
            Dir.mktmpdir do |dir|
              tmpzip = File.join(dir, "#{File.basename(absolute_path)}.zip")
              puts("cd \"#{File.dirname(absolute_path)}\"; zip -r --symlinks \"#{tmpzip}\" \"#{File.basename(absolute_path)}\" 2>&1 >/dev/null")
              system("cd \"#{File.dirname(absolute_path)}\"; zip -r --symlinks \"#{tmpzip}\" \"#{File.basename(absolute_path)}\" 2>&1 >/dev/null")
              upload_single_asset(tmpzip, upload_url_template, api_token)
            end
          else
            upload_single_asset(absolute_path, upload_url_template, api_token)
          end
        end
      end

      # Finds the unique open pull request from the given head branch.
      #
      # When +base_branch+ is provided the search is scoped to PRs targeting
      # that base. When omitted, all open PRs from +branch+ are considered.
      #
      # @raise [FastlaneError] if no open PR is found, or if multiple open PRs
      #   exist from +branch+ and +base_branch+ was not specified.
      #
      # @param repo_name [String] Full repo name with owner, e.g. "RevenueCat/purchases-ios"
      # @param branch [String] Head branch of the PR
      # @param api_token [String] GitHub API token with repo permissions
      # @param base_branch [String, nil] Base branch the PR targets (optional)
      # @return [Integer] The PR number
      def self.find_unique_open_pr_number(repo_name:, branch:, api_token:, base_branch: nil)
        prs = fetch_open_prs(repo_name: repo_name, branch: branch, base_branch: base_branch, api_token: api_token)
        validate_pr_results!(prs, branch: branch, base_branch: base_branch)

        pr = prs.first
        UI.message("Found PR ##{pr['number']}: #{pr['title']}")
        pr["number"]
      end

      private_class_method def self.fetch_open_prs(repo_name:, branch:, base_branch:, api_token:)
        owner = repo_name.split('/').first
        query_params = { head: "#{owner}:#{branch}", state: "open" }
        query_params[:base] = base_branch if base_branch
        query = URI.encode_www_form(query_params)

        target_msg = base_branch ? " into #{base_branch}" : ""
        UI.message("Looking for open PR from #{branch}#{target_msg}...")

        response = github_api_call_with_retry(
          server_url: "https://api.github.com",
          http_method: "GET",
          path: "/repos/#{repo_name}/pulls?#{query}",
          api_token: api_token
        )

        JSON.parse(response[:body])
      end

      private_class_method def self.validate_pr_results!(prs, branch:, base_branch:)
        target = base_branch ? " into #{base_branch}" : ""
        UI.user_error!("No open PR found from #{branch}#{target}") if prs.empty?

        return unless prs.size > 1

        if base_branch
          UI.important("Found #{prs.size} open PRs from #{branch} into #{base_branch}, using the most recent one")
        else
          targets = prs.filter_map { |pr| pr.dig('base', 'ref') }.join(', ')
          UI.user_error!(
            "Found #{prs.size} open PRs from #{branch} (targeting: #{targets}). " \
            "Specify base_branch to disambiguate."
          )
        end
      end

      # Enables GitHub's "auto-merge" (merge when ready) on an existing pull request
      # using the GraphQL enablePullRequestAutoMerge mutation.
      #
      # Requires the repository to have "Allow auto-merge" enabled in Settings > General.
      #
      # @param repo_name [String] Full repo name with owner, e.g. "RevenueCat/purchases-ios"
      # @param pr_number [Integer] Pull request number
      # @param api_token [String] GitHub API token with repo permissions
      # @param merge_method [String] GraphQL merge method: 'SQUASH', 'MERGE', or 'REBASE' (default: 'SQUASH')
      # @param max_retries [Integer] Maximum number of retries for transient "unstable status" errors (default: 3)
      # @param initial_wait [Integer] Seconds to wait before the first retry; doubles each attempt (default: 10)
      def self.enable_auto_merge(repo_name:, pr_number:, api_token:, merge_method: 'SQUASH', max_retries: 3, initial_wait: 10)
        UI.message("Enabling auto-merge for PR ##{pr_number}...")

        pr_response = github_api_call_with_retry(
          server_url: "https://api.github.com",
          http_method: 'GET',
          path: "/repos/#{repo_name}/pulls/#{pr_number}",
          api_token: api_token
        )
        node_id = pr_response[:json]['node_id']

        UI.user_error!("Could not retrieve node_id for PR ##{pr_number}. Auto-merge was not enabled.") if node_id.nil? || node_id.to_s.empty?

        mutation = {
          query: "mutation { enablePullRequestAutoMerge(input: {pullRequestId: \"#{node_id}\", mergeMethod: #{merge_method}}) { pullRequest { autoMergeRequest { enabledAt } } } }"
        }

        call_auto_merge_mutation_with_retry(
          mutation: mutation,
          pr_number: pr_number,
          api_token: api_token,
          max_retries: max_retries,
          initial_wait: initial_wait
        )

        UI.success("Auto-merge enabled for PR ##{pr_number}")
      end

      private_class_method def self.call_auto_merge_mutation_with_retry(mutation:, pr_number:, api_token:, max_retries:, initial_wait:)
        retries = 0
        loop do
          response = github_api_call_with_retry(
            server_url: "https://api.github.com", http_method: 'POST',
            path: '/graphql', body: mutation, api_token: api_token
          )
          graphql_errors = response[:json]['errors'] if response[:json]
          break unless graphql_errors && !graphql_errors.empty?

          error_messages = graphql_errors.map { |e| e['message'] }.join(', ')
          unless error_messages.downcase.include?('unstable status') && retries < max_retries
            UI.user_error!("Failed to enable auto-merge for PR ##{pr_number}: #{error_messages}")
          end

          retries += 1
          wait_time = initial_wait * (2**(retries - 1))
          UI.important("PR ##{pr_number} is in unstable status (checks may still be initializing). " \
                       "Retry #{retries}/#{max_retries} after #{wait_time}s...")
          sleep(wait_time)
        end
      end

      # @return [Boolean] Whether the pull request's base branch has a merge queue
      def self.merge_queue_enabled?(repo_name:, pr_number:, api_token:)
        owner, name = repo_name.split('/')
        query = {
          query: "query { repository(owner: \"#{owner}\", name: \"#{name}\") { pullRequest(number: #{pr_number}) { mergeQueue { id } } } }"
        }

        response = github_api_call_with_retry(
          server_url: "https://api.github.com", http_method: 'POST',
          path: '/graphql', body: query, api_token: api_token
        )

        graphql_errors = response[:json]['errors']
        if graphql_errors && !graphql_errors.empty?
          error_messages = graphql_errors.map { |e| e['message'] }.join(', ')
          UI.user_error!("Failed to check the merge queue for PR ##{pr_number}: #{error_messages}")
        end

        !response[:json].dig('data', 'repository', 'pullRequest', 'mergeQueue').nil?
      end

      # Adds a pull request to the repository's merge queue using the GraphQL
      # enqueuePullRequest mutation.
      #
      # Requires the repository to have a merge queue configured in its branch
      # protection rules.
      #
      # @param repo_name [String] Full repo name with owner, e.g. "RevenueCat/purchases-ios"
      # @param pr_number [Integer] Pull request number
      # @param api_token [String] GitHub API token with repo permissions
      def self.enqueue_pr(repo_name:, pr_number:, api_token:)
        UI.message("Adding PR ##{pr_number} to merge queue...")

        pr_response = github_api_call_with_retry(
          server_url: "https://api.github.com",
          http_method: 'GET',
          path: "/repos/#{repo_name}/pulls/#{pr_number}",
          api_token: api_token
        )
        node_id = pr_response[:json]['node_id']

        UI.user_error!("Could not retrieve node_id for PR ##{pr_number}. Cannot enqueue.") if node_id.nil? || node_id.to_s.empty?

        mutation = {
          query: "mutation { enqueuePullRequest(input: {pullRequestId: \"#{node_id}\"}) { mergeQueueEntry { id } } }"
        }

        response = github_api_call_with_retry(
          server_url: "https://api.github.com", http_method: 'POST',
          path: '/graphql', body: mutation, api_token: api_token
        )

        graphql_errors = response[:json]['errors'] if response[:json]
        if graphql_errors && !graphql_errors.empty?
          error_messages = graphql_errors.map { |e| e['message'] }.join(', ')
          UI.user_error!("Failed to enqueue PR ##{pr_number}: #{error_messages}")
        end

        UI.success("PR ##{pr_number} added to merge queue")
      end

      # Merges a pull request directly via the GitHub REST API.
      # All required status checks must have passed for the merge to succeed.
      def self.merge_pr(repo_name:, pr_number:, api_token:, merge_method: 'SQUASH')
        rest_merge_method = merge_method.downcase
        UI.message("Merging PR ##{pr_number} via #{rest_merge_method}...")
        github_api_call_with_retry(
          server_url: "https://api.github.com", http_method: 'PUT',
          path: "/repos/#{repo_name}/pulls/#{pr_number}/merge",
          body: { merge_method: rest_merge_method }, api_token: api_token,
          error_handlers: {
            405 => proc { |r| UI.user_error!("PR ##{pr_number} is not mergeable (may have conflicts): #{r[:body]}") },
            409 => proc { |r| UI.user_error!("PR ##{pr_number} could not be merged (required checks may not have passed): #{r[:body]}") },
            '*' => proc { |r| UI.user_error!("Failed to merge PR ##{pr_number}: GitHub responded with #{r[:status]}: #{r[:body]}") }
          }
        )
        UI.success("PR ##{pr_number} merged successfully")
      end

      # Updates a pull request branch by merging the base branch into the head branch.
      # This is equivalent to clicking "Update branch" in the GitHub UI.
      #
      # @param repo_name [String] Full repo name with owner, e.g. "RevenueCat/purchases-ios"
      # @param pr_number [Integer] Pull request number
      # @param api_token [String] GitHub API token with repo permissions
      def self.update_pr_branch(repo_name:, pr_number:, api_token:)
        UI.message("Updating branch for PR ##{pr_number}...")
        github_api_call_with_retry(
          server_url: "https://api.github.com",
          http_method: 'PUT',
          path: "/repos/#{repo_name}/pulls/#{pr_number}/update-branch",
          body: {},
          api_token: api_token,
          error_handlers: {
            422 => proc { |r| UI.user_error!("Cannot update PR ##{pr_number} branch (may have conflicts or unexpected HEAD SHA): #{r[:body]}") },
            '*' => proc { |r| UI.user_error!("Failed to update branch for PR ##{pr_number}: GitHub responded with #{r[:status]}: #{r[:body]}") }
          }
        )
        UI.success("Branch updated for PR ##{pr_number}")
      end

      # Sends a Slack notification when auto-merge fails
      # @param repo_name [String] Repository name (without owner)
      # @param pr_title [String] Pull request title
      # @param error_message [String] Error message describing the failure
      # @param slack_url [String] Slack webhook URL
      def self.notify_auto_merge_failure(repo_name, pr_title, error_message, slack_url)
        return if slack_url.nil? || slack_url.empty?

        message = "Failed to enable auto-merge for PR in #{repo_name}: #{pr_title}"

        Actions::SlackAction.run(
          message: message,
          slack_url: slack_url,
          success: false,
          default_payloads: [],
          attachment_properties: {
            fields: [
              { title: "Repository", value: repo_name, short: true },
              { title: "PR Title", value: pr_title, short: true },
              { title: "Error", value: error_message, short: false }
            ]
          }
        )
      rescue StandardError => e
        UI.error("Failed to send Slack notification: #{e.message}")
      end

      def self.upload_single_asset(file, url_template, api_token)
        require 'addressable/template'

        file_name = File.basename(file)
        expanded_url = Addressable::Template.new(url_template).expand(name: file_name).to_s
        headers = { 'Content-Type' => 'application/zip' }

        UI.important("Uploading #{file_name}")

        github_api_call_with_retry(
          api_token: api_token,
          http_method: 'POST',
          headers: headers,
          url: expanded_url,
          raw_body: File.read(file),
          error_handlers: {
            '*' => proc do |result|
              UI.error("GitHub responded with #{result[:status]}:#{result[:body]}")
              UI.user_error!("Failed to upload asset #{file_name} to GitHub.")
            end
          }
        )

        UI.success("Successfully uploaded #{file_name}.")
      end
    end
  end
end
