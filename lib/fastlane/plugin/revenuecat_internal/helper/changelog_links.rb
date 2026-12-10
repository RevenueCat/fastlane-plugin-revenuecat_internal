require 'fastlane_core/ui/ui'
require 'open3'
require 'tmpdir'
require 'uri'
require_relative 'github_helper'

module Fastlane
  module Helper
    class ChangelogLinks
      REPOSITORY_NAME = /\A[a-z0-9_.-]+\z/i
      COMMIT_SHA = /\A[0-9a-f]{40}\z/
      TITLE_PART = /(?<code>(?<ticks>(?<![\\\x60])\x60+(?!\x60)).*?(?<!\x60)\k<ticks>(?!\x60))|[^\x60]+|\x60+/
      # GitHub links a reference that names its repository to that repository. A bare #123 would link to the public repository.
      ESCAPED_PART = %r{(?<reference>(?<![\w./-])[a-z0-9][a-z0-9-]*/[a-z0-9][\w.-]*#[0-9]+\b)|[\\\x60*\[\]<>~|&#]|(?<![[:alnum:]])_|_(?![[:alnum:]])}i

      def self.build(internal_repo_name, public_repo_name, **options)
        return unless public_repo_name

        new(internal_repo_name, public_repo_name, **options)
      rescue FastlaneCore::Interface::FastlaneError => e
        FastlaneCore::UI.important("#{e.message} Continuing without changelog links.")
        nil
      end

      def initialize(internal_repo_name, public_repo_name, snapshot_tag: nil, github_token: nil)
        validate_repository_name!(internal_repo_name, 'internal repository name (repo_name)')
        validate_repository_name!(public_repo_name, 'public repository name (public_repo_name)')
        @internal_repo = "RevenueCat/#{internal_repo_name}"
        @public_repo = "RevenueCat/#{public_repo_name}"
        @public_repo_url = "https://github.com/#{@public_repo}"
        @snapshot_tag = snapshot_tag
        @github_token = github_token
      end

      def line(entry)
        pull_request_repo = entry.pull_request_repo || @internal_repo
        verified_pr = GitHubHelper.verified_changelog_pr(entry.pull_request, entry.source_sha, pull_request_repo, @github_token)
        pr_number = verified_pr&.dig('number')
        if pr_number.kind_of?(Integer) && pr_number.positive?
          internal_pr = " (#{pull_request_link(pull_request_repo, pr_number)})"
        end

        parts = public_pr_import(entry.title, verified_pr) || { title: entry.title, attribution: entry.attribution }
        title = entry.title_is_markdown ? parts[:title] : markdown_text(parts[:title], preserve_code: true)
        "* #{title}#{public_reference(entry.source_sha)}#{parts[:contributor]}#{markdown_text(parts[:attribution])}#{internal_pr}#{entry.extra_notes}"
      end

      private

      def validate_repository_name!(name, option)
        return if name.kind_of?(String) && name.valid_encoding? && REPOSITORY_NAME.match?(name) && name != '.' && name != '..'

        FastlaneCore::UI.user_error!("Invalid #{option} #{name.inspect}. Pass a GitHub repository name without an owner.")
      end

      def pull_request_link(repository, number)
        "[#{repository}##{number}](https://github.com/#{repository}/pull/#{number})"
      end

      def public_reference(source_sha)
        commits = source_sha ? public_commits : {}
        public_sha = commits&.dig(source_sha)
        return " ([`#{public_sha[0, 7]}`](#{@public_repo_url}/commit/#{public_sha}))" if public_sha

        problem = missing_public_commit_problem(source_sha, commits)
        return snapshot_reference(problem) if @snapshot_tag
        return '' if commits.nil?

        FastlaneCore::UI.important("#{problem} Continuing without a public commit link for this entry.")
        ''
      end

      def missing_public_commit_problem(source_sha, commits)
        if commits.nil?
          "Public commit history is unavailable for source commit #{source_sha}."
        elsif source_sha.nil?
          "This change has no source commit SHA."
        elsif commits.key?(source_sha)
          "Multiple commits on the public default branch of #{@public_repo_url} claim source SHA #{source_sha}."
        else
          "Source commit #{source_sha} has no match on the public default branch of #{@public_repo_url}."
        end
      end

      def snapshot_reference(problem)
        FastlaneCore::UI.important("#{problem} Using the public release snapshot for hotfix #{@snapshot_tag}.")
        " ([public release snapshot](#{@public_repo_url}/tree/refs/tags/#{URI.encode_www_form_component(@snapshot_tag)}))"
      end

      def public_commits
        return @public_commits if defined?(@public_commits)

        @public_commits = Dir.mktmpdir('sdk-changelog-') do |directory|
          # Only commit objects are needed to read their SHAs and Copybara trailers.
          git(directory, '-c', 'credential.helper=', '-c', 'core.askPass=', '-c', 'http.lowSpeedLimit=1', '-c', 'http.lowSpeedTime=30',
              'clone', '--quiet', '--bare', '--single-branch', '--no-tags', '--filter=tree:0', "#{@public_repo_url}.git", '.')
          history = git(directory, 'log', '-z', '--format=%H%x09%(trailers:key=GitOrigin-RevId,valueonly,unfold,separator=%x2C)')
          public_shas = {}
          origins = {}
          history.split("\0").each do |record|
            public_sha, origin_sha = record.split("\t", 2)
            next unless COMMIT_SHA.match?(public_sha)

            public_shas[public_sha] = public_sha
            # A duplicate origin is ambiguous. An exact public SHA still takes precedence.
            origins[origin_sha] = origins.key?(origin_sha) ? nil : public_sha if COMMIT_SHA.match?(origin_sha)
          end
          origins.merge(public_shas)
        end
      rescue IOError, SystemCallError
        FastlaneCore::UI.important("Could not read public commit history from #{@public_repo_url}. Continuing without public commit links.")
        @public_commits = nil
      end

      def git(directory, *arguments)
        environment = { 'GIT_TERMINAL_PROMPT' => '0', 'GIT_ASKPASS' => nil, 'SSH_ASKPASS' => nil, 'GIT_DIR' => nil, 'GIT_WORK_TREE' => nil }
        stdout, _stderr, status = Open3.capture3(environment, 'git', *arguments, chdir: directory, binmode: true)
        return stdout if status.success?

        raise IOError, "Could not read public Git history"
      end

      def markdown_text(text, preserve_code: false)
        text = text.gsub(/\p{Bidi_Control}/, '').gsub(/[[:cntrl:]]/, ' ')
        return escape_markdown(text) unless preserve_code

        text.gsub(TITLE_PART) { |part| Regexp.last_match(:code) ? part : escape_markdown(part) }
      end

      # The import-public-pr job of sdks-circleci-orb opens the internal PR as a bot, so the contributor is only in its title and body.
      def public_pr_import(title, pull_request)
        return unless pull_request

        reference = title.match(/\A(?<title>.+) \(#{Regexp.escape(@public_repo)}#(?<number>[0-9]+)\) via @(?<contributor>[a-z0-9-]+)\z/i)
        return unless reference

        url = "#{@public_repo_url}/pull/#{reference[:number]}"
        body = pull_request['body'].to_s.match(/\AImports #{Regexp.escape(url)} by @#{reference[:contributor]} at [0-9a-f]{40}, approved by @(?<approver>[a-z0-9-]+)\./i)
        return unless body

        title = reference[:title]
        title = "[EXTERNAL] #{title}" unless title.start_with?('[EXTERNAL] ')
        { title: title,
          contributor: " via **@#{reference[:contributor]}** (#{pull_request_link(@public_repo, reference[:number])})",
          attribution: " via @#{body[:approver]}" }
      end

      def escape_markdown(text)
        text.gsub(ESCAPED_PART) { |part| Regexp.last_match(:reference) ? part : "\\#{part}" }
      end
    end
  end
end
