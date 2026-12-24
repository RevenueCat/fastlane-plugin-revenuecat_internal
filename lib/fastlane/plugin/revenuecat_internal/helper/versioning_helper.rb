require 'fastlane_core/ui/ui'
require 'fastlane/action'
require 'fastlane/actions/github_api'
require_relative 'changelog_links'
require_relative 'github_helper'
require_relative 'release_tags_helper'
require_relative 'update_hybrids_versions_file_helper'
require_relative '../constants'

module Fastlane
  UI = FastlaneCore::UI unless Fastlane.const_defined?(:UI)
  BUMP_VALUES = {
    skip: 0,
    patch: 1,
    minor: 2,
    major: 3
  }

  BUMP_PER_LABEL = {
    major: %w[pr:breaking].to_set,
    minor: %w[pr:feat pr:force_minor].to_set,
    patch: %w[pr:fix pr:phc_dependencies pr:force_patch].to_set,
    skip: %w[pr:other pr:next_release pr:dependencies].to_set
  }

  module Helper
    # rubocop:disable Metrics/ClassLength
    class VersioningHelper
      # This assumes all hybrids have the same format in the VERSIONS.md.
      # When doing .gsub(/[[:space:]]/, '').split('|'), the first item is "", that's why the indexes here start with 1
      ChangelogEntry = Struct.new(:title, :pr_reference, :attribution, :source_sha, :pull_request, :pull_request_repo, :extra_notes, :title_is_markdown, keyword_init: true) do
        def line(include_pr_reference: true)
          reference = " (#{pr_reference})" if include_pr_reference && pr_reference
          "* #{title}#{reference}#{attribution}#{extra_notes}"
        end
      end

      LATEST_VERSION_COLUMN = 1
      IOS_VERSION_COLUMN = 2
      ANDROID_VERSION_COLUMN = 3
      PHC_VERSION_COLUMN = 4

      def self.determine_next_version_using_labels(repo_name, github_token, rate_limit_sleep, include_prereleases, current_version, fallback_pr_lookup: false)
        old_version = latest_version_number(include_prereleases: include_prereleases, current_version: current_version)
        UI.important("Determining next version after #{old_version}")

        commits = commits_since_version(github_token, old_version, repo_name)

        type_of_bump = get_type_of_bump_from_commits(commits, github_token, rate_limit_sleep, repo_name, fallback_pr_lookup: fallback_pr_lookup)

        if type_of_bump == :major && current_version
          latest_major = latest_version_number(include_prereleases: include_prereleases).split('.').first
          current_major = current_version.split('.').first
          if latest_major != current_major
            UI.user_error!("Cannot release a new major version after #{current_major} because there already exists a greater major version (#{latest_major})")
          end
        end

        UI.important("Type of bump after version #{old_version} is #{type_of_bump}")

        return calculate_next_version(old_version, type_of_bump, false), type_of_bump
      end

      def self.omit_changelog_pr_references?(omit_pr_references, public_repo_name)
        return false unless omit_pr_references
        return true unless public_repo_name

        UI.important("public_repo_name takes precedence over omit_pr_references_in_changelog_files. Remove omit_pr_references_in_changelog_files from this Fastfile action.")
        false
      end

      def self.auto_generate_changelog(*arguments, **options)
        auto_generate_changelog_variants(*arguments, **options)[:with_pr_references]
      end

      # rubocop:disable Metrics/PerceivedComplexity
      def self.auto_generate_changelog_variants(repo_name, github_token, rate_limit_sleep, include_prereleases, hybrid_common_version, versions_file_path, target_tag = nil,
                                                filter_labels: nil, exclude_labels: nil, cross_repo_pr_reference: '', include_purchases_js: false, fallback_pr_lookup: false, public_repo_name: nil)
        links = ChangelogLinks.build(repo_name, public_repo_name, github_token: github_token)
        filter_labels = nil if filter_labels&.empty?
        exclude_labels = nil if exclude_labels&.empty?
        cross_repo_pr_reference = cross_repo_pr_reference.to_s.strip
        changelog_sections = empty_changelog_sections

        last_phc_dep_entry = nil

        commits_with_pr_items(repo_name, github_token, rate_limit_sleep, target_tag, include_prereleases, Actions.git_branch, fallback_pr_lookup).map do |commit, items, mirrored_pr_reference|
          name = commit["commit"]["author"]["name"]

          sha = commit["sha"]
          message = commit["commit"]["message"].lines.first.to_s.strip
          case items.size
          when 1
            item = items.first

            all_labels = item["labels"].map { |label_info| label_info["name"].downcase }.to_set
            next if filter_labels && (all_labels & filter_labels.map(&:downcase).to_set).empty?
            next if exclude_labels && !(all_labels & exclude_labels.map(&:downcase).to_set).empty?

            entry = if mirrored_pr_reference
                      mirrored_repo = "RevenueCat/#{mirrored_pr_reference[:repo_name]}"
                      # Public commits name the internal commit they were exported from, and get_mirrored_pr_items checked that the PR merged as it.
                      add_pull_request_to_changelog_sections(changelog_sections, item, name, mirrored_repo, mirrored_pr_reference[:origin_sha], pull_request_repo: mirrored_repo)
                    else
                      add_pull_request_to_changelog_sections(changelog_sections, item, name, cross_repo_pr_reference, sha)
                    end
            next if entry.nil?

            if all_labels.include?("pr:phc_dependencies") && last_phc_dep_entry.nil?
              last_phc_dep_entry = entry
            end
          when 0
            unless filter_labels
              UI.important("Cannot find pull request associated to #{sha}. Using commit information and adding it to the Other section")
              message = message.sub(GitHubHelper::SQUASH_PR_SUFFIX, '') if links
              changelog_sections[:other].push(ChangelogEntry.new(title: message, attribution: " via #{name}", source_sha: sha))
            end
          else
            pr_numbers = items.map { |multi_item| "##{multi_item['number']}" }.join(', ')
            UI.user_error!("Cannot generate changelog. Multiple PRs (#{pr_numbers}) match commit #{sha} and disambiguation by merge_commit_sha did not yield a single match.")
          end
        end

        if last_phc_dep_entry && hybrid_common_version && versions_file_path
          last_phc_dep_entry.extra_notes = native_releases_links(github_token, hybrid_common_version, versions_file_path, include_purchases_js: include_purchases_js)
        end

        without_pr_references = build_changelog_sections(changelog_sections, include_pr_references: false)
        with_pr_references = if public_repo_name && !links
                               without_pr_references
                             else
                               build_changelog_sections(changelog_sections, links: links)
                             end
        { with_pr_references: with_pr_references, without_pr_references: without_pr_references }
      end
      # rubocop:enable Metrics/PerceivedComplexity

      def self.released_pull_request_numbers(repo_name, github_token, rate_limit_sleep, version)
        tag = Helper::ReleaseTagsHelper.tag_for_version(version)
        head_sha, tag_sha = Actions.sh('git', 'rev-parse', 'HEAD', "#{tag}^{commit}", log: false).split
        UI.user_error!("Check out #{tag} first: the release's PRs are read from the commits up to HEAD.") unless head_sha == tag_sha

        include_prereleases = version.include?(DELIMITER_PRERELEASE)
        repository = Helper::GitHubHelper.github_api_call_with_retry(server_url: 'https://api.github.com',
                                                                     path: "/repos/RevenueCat/#{repo_name}",
                                                                     http_method: 'GET',
                                                                     body: {},
                                                                     api_token: github_token)
        default_branch = JSON.parse(repository[:body])["default_branch"]
        commits_with_pr_items(repo_name, github_token, rate_limit_sleep, version, include_prereleases, default_branch, true).filter_map do |commit, items, mirrored_pr_reference|
          # `git cherry-pick -x` appends this line after any earlier one, which is how hotfix releases carry their fix.
          picked_sha = commit["commit"]["message"].scan(/^\(cherry picked from commit (\h{40})\)$/).flatten.last
          items = Helper::GitHubHelper.get_pr_resp_items_for_sha(picked_sha, github_token, rate_limit_sleep, repo_name, default_branch, fallback_commit_message: commit["commit"]["message"]) if items.empty? && picked_sha
          next if mirrored_pr_reference || items.size != 1 || get_type_of_change_from_pr_info(items.first).include?("pr:next_release")

          items.first["number"]
        end.uniq
      end

      def self.changelog_for_pull_request(pull_request, author_name, include_pr_references: true, links: nil)
        changelog_sections = empty_changelog_sections
        add_pull_request_to_changelog_sections(changelog_sections, pull_request, author_name, '', pull_request['merge_commit_sha'])
        build_changelog_sections(changelog_sections, include_pr_references: include_pr_references, links: links)
      end

      def self.changelog_for_dependency_update(changelog_entry, links: nil)
        changelog_sections = empty_changelog_sections
        title, newline, notes = changelog_entry.partition("\n")
        changelog_sections[:revenuecat_sdk][:dependency_updates].push(ChangelogEntry.new(title: title, attribution: '', extra_notes: "#{newline}#{notes}", title_is_markdown: true))
        build_changelog_sections(changelog_sections, links: links)
      end

      def self.platform_changelogs(releases, platform)
        platform_changelogs = []
        releases.each do |release|
          platform_changelogs.push("  * [#{platform} #{release['name']}](#{release['html_url']})")
        end
        platform_changelogs
      end

      def self.calculate_next_version(current_version, type_of_bump, snapshot)
        return current_version if type_of_bump == :skip

        is_prerelease = %w(alpha beta rc).any? { |prerelease| current_version.include?(prerelease) }
        is_valid_version = current_version.match?("^[0-9]+.[0-9]+.[0-9]+((-(alpha|beta|rc).[0-9]+)|(\\+[a-zA-Z0-9.]+))?$")

        UI.user_error!("Invalid version number: #{current_version}. Expected 3 numbers separated by '.' optionally with either a prerelease modifier or build metadata") unless is_valid_version

        delimiters = %w[. - +]
        version_split = current_version.split(Regexp.union(delimiters))

        major = version_split[0]
        minor = version_split[1]
        patch = version_split[2]

        if is_prerelease
          next_version = "#{major}.#{minor}.#{patch}"
        else
          case type_of_bump
          when :major
            next_version = "#{major.to_i + 1}.0.0"
          when :minor
            next_version = "#{major}.#{minor.to_i + 1}.0"
          else
            next_version = "#{major}.#{minor}.#{patch.to_i + 1}"
          end
        end

        snapshot ? "#{next_version}-SNAPSHOT" : next_version
      end

      def self.detect_bump_type(version_name_a, version_name_b)
        if version_name_a == version_name_b
          return :none
        end

        version_a = Gem::Version.new(version_name_a)
        version_b = Gem::Version.new(version_name_b)

        version_a_number_segments = version_name_a.to_s.split('.').length
        version_b_number_segments = version_name_b.to_s.split('.').length

        if version_a_number_segments != version_b_number_segments
          UI.error("Can't detect bump type because version #{version_a} and #{version_b} have a different format")
          return :none
        end

        if version_a_number_segments != 3
          UI.error("Can't detect bump type because versions don't follow format x.y.z")
          return :none
        end

        same_major = version_a.canonical_segments[0] == version_b.canonical_segments[0]
        same_minor = version_a.canonical_segments[1] == version_b.canonical_segments[1]
        if same_major && same_minor
          :patch
        elsif same_major
          :minor
        else
          :major
        end
      end

      def self.validate_input_if_appending_phc_version?(append_phc_version_if_next_version_is_not_prerelease, hybrid_common_version)
        if append_phc_version_if_next_version_is_not_prerelease
          UI.user_error!("Cannot append a nil PHC version.") if hybrid_common_version.nil?
          UI.user_error!("Cannot append a blank PHC version.") if hybrid_common_version.strip.empty?
        end
      end

      def self.validate_new_version_if_appending_phc_version?(append_phc_version_if_next_version_is_not_prerelease, new_version_number, hybrid_common_version)
        if append_phc_version_if_next_version_is_not_prerelease && (new_version_number.include?(DELIMITER_BUILD_METADATA) && new_version_number.partition(DELIMITER_BUILD_METADATA).last != hybrid_common_version)
          UI.user_error!(
            "Asked to append PHC version (+#{hybrid_common_version}), " \
            "but the provided version (#{new_version_number}) already has metadata " \
            "(+#{new_version_number.partition(DELIMITER_BUILD_METADATA).last})."
          )
        end
      end

      def self.append_phc_version_if_necessary(append_phc_version_if_next_version_is_not_prerelease, include_prereleases, hybrid_common_version, new_version_number)
        if append_phc_version_if_next_version_is_not_prerelease && should_append_phc_version?(include_prereleases, hybrid_common_version, new_version_number)
          UI.important(
            "Appending PHC version (+#{hybrid_common_version}) to new version (#{new_version_number}), as instructed."
          )
          return "#{new_version_number}+#{hybrid_common_version}"
        end
        return new_version_number
      end

      # rubocop:disable Metrics/PerceivedComplexity
      private_class_method def self.should_append_phc_version?(include_prereleases, hybrid_common_version, new_version_number)
        if include_prereleases
          # The BumpVersionUpdateChangelogCreatePrAction's parameter is called is_prerelease.
          UI.important("Not appending PHC version, because is_prerelease is true.")
          return false
        elsif hybrid_common_version.nil?
          UI.important("Not appending PHC version, because PHC version is nil.")
          return false
        elsif hybrid_common_version.strip.empty?
          UI.important("Not appending PHC version, because PHC version is empty.")
          return false
        elsif new_version_number.nil?
          UI.important("Not appending PHC version, because new version is nil.")
          return false
        elsif new_version_number.strip.empty?
          UI.important("Not appending PHC version, because new version is empty.")
          return false
        elsif new_version_number.include?(DELIMITER_PRERELEASE)
          UI.important("Not appending PHC version, because new version is a pre-release version.")
          return false
        elsif new_version_number.include?(DELIMITER_BUILD_METADATA)
          UI.important("Not appending PHC version, because new version already contains build metadata.")
          return false
        end

        true
      end

      private_class_method def self.commits_with_pr_items(repo_name, github_token, rate_limit_sleep, target_tag, include_prereleases, base_branch, fallback_pr_lookup)
        Actions.sh("git fetch --tags -f")
        old_version = latest_version_number_smaller_than(target_tag, include_prereleases: include_prereleases)
        UI.important("Reading the commits since #{old_version}")

        commits_since_version(github_token, old_version, repo_name).map do |commit|
          [commit, *get_pr_items_for_commit(commit, github_token, rate_limit_sleep, repo_name, base_branch, fallback_pr_lookup)]
        end
      end

      private_class_method def self.commits_since_version(github_token, old_version, repo_name)
        if Helper::ReleaseTagsHelper.tag_prefix.empty?
          Helper::GitHubHelper.get_commits_since_old_version(github_token, old_version, repo_name)
        else
          # The monorepo history has every SDK's commits, too many for GitHub's compare API.
          Helper::ReleaseTagsHelper.project_folder_commits_since_tag(Helper::ReleaseTagsHelper.tag_for_version(old_version))
        end
      end

      private_class_method def self.latest_version_number(include_prereleases: false, current_version: nil)
        tags = Helper::ReleaseTagsHelper
               .versions
               .select do |tag|
                 version, metadata = tag.split(DELIMITER_BUILD_METADATA)
                 Gem::Version.correct?(version) && (metadata.nil? || is_build_metadata(metadata))
               end

        unless include_prereleases
          tags = tags.select { |tag| tag.match("^[0-9]+.[0-9]+.[0-9]+(\\+(#{PATTERN_BUILD_METADATA}))?$") }
        end

        # If current_version is provided, consider only the tags for the same major
        if current_version
          tags = tags.select { |tag| tag.split('.')[0] == current_version.split('.')[0] }
        end

        tags.max_by do |tag|
          version, = tag.split(DELIMITER_BUILD_METADATA)
          Gem::Version.new(version)
        end
      end

      private_class_method def self.latest_version_number_smaller_than(target_tag, include_prereleases: false)
        return latest_version_number(include_prereleases: include_prereleases) if target_tag.nil? || target_tag.strip.empty?

        target_version, = target_tag.split(DELIMITER_BUILD_METADATA)
        unless Gem::Version.correct?(target_version)
          UI.user_error!("Invalid target tag: #{target_tag}")
        end

        tags = Helper::ReleaseTagsHelper
               .versions
               .select do |tag|
                 version, metadata = tag.split(DELIMITER_BUILD_METADATA)
                 Gem::Version.correct?(version) && (metadata.nil? || is_build_metadata(metadata))
               end

        unless include_prereleases
          tags = tags.select { |tag| tag.match("^[0-9]+.[0-9]+.[0-9]+(\\+(#{PATTERN_BUILD_METADATA}))?$") }
        end

        lower_tags = tags.select do |tag|
          version, = tag.split(DELIMITER_BUILD_METADATA)
          Gem::Version.new(version) < Gem::Version.new(target_version)
        end

        lower_tags.max_by do |tag|
          version, = tag.split(DELIMITER_BUILD_METADATA)
          Gem::Version.new(version)
        end
      end

      private_class_method def self.empty_changelog_sections
        {
          revenuecat_sdk: {
            breaking_changes: [],
            new_features: [],
            fixes: [],
            dependency_updates: [],
            functionalities: {}
          },
          revenuecatui_sdk: {
            breaking_changes: [],
            new_features: [],
            fixes: [],
            dependency_updates: [],
            functionalities: {}
          },
          other: []
        }
      end

      private_class_method def self.add_pull_request_to_changelog_sections(changelog_sections, item, author_name, cross_repo_pr_reference, source_sha, pull_request_repo: nil)
        types_of_change = get_type_of_change_from_pr_info(item)
        return nil if types_of_change.include?("pr:next_release") || types_of_change.include?("pr:changelog_ignore")

        entry = ChangelogEntry.new(title: item['title'],
                                   pr_reference: "#{cross_repo_pr_reference}##{item['number']}",
                                   attribution: " via #{author_name} (@#{item['user']['login']})",
                                   source_sha: source_sha,
                                   pull_request: item,
                                   pull_request_repo: pull_request_repo)
        section = get_section_depending_on_types_of_change(types_of_change)
        sdk_section = types_of_change.include?("pr:revenuecatui") ? :revenuecatui_sdk : :revenuecat_sdk

        if section.kind_of?(Array) && section.first == :functionalities
          functionality_name = section[1]
          subsection = section[2]
          changelog_sections[sdk_section][:functionalities][functionality_name] ||= {}
          changelog_sections[sdk_section][:functionalities][functionality_name][subsection] ||= []
          changelog_sections[sdk_section][:functionalities][functionality_name][subsection].push(entry)
        elsif section == :other
          changelog_sections[:other].push(entry)
        elsif changelog_sections[sdk_section].key?(section)
          changelog_sections[sdk_section][section].push(entry)
        end
        entry
      end

      private_class_method def self.build_changelog_sections(changelog_sections, include_pr_references: true, links: nil)
        lines = lambda do |entries|
          entries.map { |entry| links ? links.line(entry) : entry.line(include_pr_reference: include_pr_references) }.join("\n")
        end
        sections = []
        standard_sections = [
          [:breaking_changes, "### 💥 Breaking Changes"],
          [:new_features, "### ✨ New Features"],
          [:fixes, "### 🐞 Bugfixes"],
          [:dependency_updates, "### 📦 Dependency Updates"]
        ]
        subsection_types = [:new_features, :fixes]

        [:revenuecat_sdk, :revenuecatui_sdk].each do |sdk|
          sdk_content = []
          sdk_name = sdk == :revenuecat_sdk ? "RevenueCat SDK" : "RevenueCatUI SDK"
          sdk_content << "## #{sdk_name}"

          # Handle standard sections (non-functionality specific changes)
          standard_sections.each do |section_name, title|
            items = changelog_sections[sdk][section_name]
            next if items.empty?

            sdk_content << "#{title}\n#{lines.call(items)}"
          end

          # Handle functionality-specific sections
          changelog_sections[sdk][:functionalities].each do |functionality, subsections|
            functionality_content = []

            subsection_types.each do |subsection|
              next if subsections[subsection].nil? || subsections[subsection].empty?

              title = subsection == :new_features ? "#### ✨ New Features" : "#### 🐞 Bugfixes"
              functionality_content << "#{title}\n#{lines.call(subsections[subsection])}"
            end

            unless functionality_content.empty?
              sdk_content << "### #{functionality.split.map(&:capitalize).join(' ')}"
              sdk_content.concat(functionality_content)
            end
          end

          sections << sdk_content.join("\n") unless sdk_content.size == 1
        end

        # Add global Other Changes section
        unless changelog_sections[:other].empty?
          sections << "### 🔄 Other Changes\n#{lines.call(changelog_sections[:other])}"
        end

        sections.join("\n\n")
      end

      private_class_method def self.get_section_depending_on_types_of_change(change_types)
        if change_types.include?("pr:breaking")
          :breaking_changes
        elsif change_types.include?("pr:feat")
          if (functionality_label = change_types.find { |type| type.start_with?("feat:") })
            [:functionalities, functionality_label.sub("feat:", "").strip, :new_features]
          else
            :new_features
          end
        elsif change_types.include?("pr:fix")
          if (functionality_label = change_types.find { |type| type.start_with?("feat:") })
            [:functionalities, functionality_label.sub("feat:", "").strip, :fixes]
          else
            :fixes
          end
        elsif change_types.any? { |type| type == "pr:dependencies" || type == "pr:phc_dependencies" }
          :dependency_updates
        else
          :other
        end
      end
      # rubocop:enable Metrics/PerceivedComplexity

      private_class_method def self.get_type_of_change_from_pr_info(pr_info)
        pr_info["labels"]
          .map { |label_info| label_info["name"].downcase }
          .select { |label| Helper::GitHubHelper::SUPPORTED_PR_LABELS.include?(label) || label.start_with?("feat:") || label == "pr:revenuecatui" }
          .to_set
      end

      private_class_method def self.get_type_of_bump_from_commits(commits, github_token, rate_limit_sleep, repo_name, fallback_pr_lookup: false)
        base_branch = Actions.git_branch

        type_of_bump = :skip
        commits.each do |commit|
          break if type_of_bump == :major

          type_of_bump_for_commit = get_type_of_bump_for_commit(commit, github_token, rate_limit_sleep, repo_name, base_branch, fallback_pr_lookup)
          next if type_of_bump_for_commit.nil?

          type_of_bump = [type_of_bump, type_of_bump_for_commit].max_by { |t| BUMP_VALUES[t] }
        end
        type_of_bump
      end

      # Returns the PRs that put +commit+ on +base_branch+, and the commit's mirrored_pr_reference when
      # they belong to the repo the commit was mirrored from (nil otherwise).
      private_class_method def self.get_pr_items_for_commit(commit, github_token, rate_limit_sleep, repo_name, base_branch, fallback_pr_lookup)
        mirrored_pr_reference = Helper::GitHubHelper.mirrored_pr_reference(commit["commit"]["message"])
        if mirrored_pr_reference
          mirrored_items = Helper::GitHubHelper.get_mirrored_pr_items(mirrored_pr_reference, github_token, rate_limit_sleep)
          return [mirrored_items, mirrored_pr_reference] unless mirrored_items.empty?
        end

        fallback_commit_message = fallback_pr_lookup ? commit["commit"]["message"] : nil
        [Helper::GitHubHelper.get_pr_resp_items_for_sha(commit["sha"], github_token, rate_limit_sleep, repo_name, base_branch, fallback_commit_message: fallback_commit_message), nil]
      end

      private_class_method def self.get_type_of_bump_for_commit(commit, github_token, rate_limit_sleep, repo_name, base_branch, fallback_pr_lookup)
        sha = commit["sha"]
        items, = get_pr_items_for_commit(commit, github_token, rate_limit_sleep, repo_name, base_branch, fallback_pr_lookup)

        if items.size == 0
          UI.important("There is no pull request associated with #{sha}")
          return nil
        elsif items.size > 1
          pr_numbers = items.map { |item| "##{item['number']}" }.join(', ')
          UI.user_error!("Cannot determine next version. Multiple PRs (#{pr_numbers}) match commit #{sha} and disambiguation by merge_commit_sha did not yield a single match.")
        end

        commit_supported_labels = get_type_of_change_from_pr_info(items.first)
        # Filter out pr:changelog_ignore as it shouldn't affect version determination
        labels_for_version = commit_supported_labels.reject { |label| label == "pr:changelog_ignore" }.to_set
        get_type_of_bump_from_types_of_change(labels_for_version)
      end

      private_class_method def self.get_type_of_bump_from_types_of_change(change_types)
        if change_types.intersection(BUMP_PER_LABEL[:major]).size > 0
          :major
        elsif change_types.intersection(BUMP_PER_LABEL[:minor]).size > 0
          :minor
        elsif change_types.intersection(BUMP_PER_LABEL[:patch]).size > 0
          :patch
        else
          :skip
        end
      end

      def self.native_releases_links(github_token, phc_version, versions_file_path, include_purchases_js: false)
        latest_release_row = File.readlines(versions_file_path)[2]
        if latest_release_row.nil?
          UI.error("Can't detect iOS and Android version for version #{phc_version} of purchases-hybrid-common. Empty VERSIONS.md")
          return ""
        end

        versions_latest_release = latest_release_row.gsub(/[[:space:]]/, '').split('|')
        if versions_latest_release.count < 5
          UI.error("Can't detect iOS and Android version for version #{phc_version} of purchases-hybrid-common. Malformed VERSIONS.md")
          return ""
        end

        previous_ios_version = extract_semver_from_versions_file(versions_latest_release[IOS_VERSION_COLUMN])
        unless Gem::Version.correct?(previous_ios_version)
          UI.error("Malformed iOS version #{previous_ios_version} for version #{phc_version} of purchases-hybrid-common.")
          return ""
        end

        previous_android_version = extract_semver_from_versions_file(versions_latest_release[ANDROID_VERSION_COLUMN])
        unless Gem::Version.correct?(previous_android_version)
          UI.error("Malformed Android version #{previous_android_version} for version #{phc_version} of purchases-hybrid-common.")
          return ""
        end

        new_android_version = Helper::UpdateHybridsVersionsFileHelper.get_android_version_for_hybrid_common_version(phc_version, github_token)
        UI.message("Obtained android version #{new_android_version} for PHC version #{phc_version}")
        new_ios_version = Helper::UpdateHybridsVersionsFileHelper.get_ios_version_for_hybrid_common_version(phc_version, github_token)
        UI.message("Obtained ios version #{new_ios_version} for PHC version #{phc_version}")

        android_releases = Helper::GitHubHelper.get_releases_between_tags(github_token, previous_android_version, new_android_version, REPO_NAME_ANDROID)
        ios_releases = Helper::GitHubHelper.get_releases_between_tags(github_token, previous_ios_version, new_ios_version, REPO_NAME_IOS)

        native_dependency_changelogs = [""]
        native_dependency_changelogs += platform_changelogs(android_releases, 'Android')
        native_dependency_changelogs += platform_changelogs(ios_releases, 'iOS')
        if include_purchases_js
          previous_phc_version = extract_semver_from_versions_file(versions_latest_release[PHC_VERSION_COLUMN])
          native_dependency_changelogs += js_releases_links(github_token, previous_phc_version, phc_version)
        end
        native_dependency_changelogs.join("\n")
      end

      private_class_method def self.js_releases_links(github_token, previous_phc_version, new_phc_version)
        unless Gem::Version.correct?(previous_phc_version)
          UI.user_error!("Malformed previous PHC version #{previous_phc_version} for version #{new_phc_version} of purchases-hybrid-common.")
        end

        previous_js_version = Helper::UpdateHybridsVersionsFileHelper.get_js_version_for_hybrid_common_version(previous_phc_version, github_token)
        UI.message("Obtained purchases-js version #{previous_js_version} for previous PHC version #{previous_phc_version}")
        new_js_version = Helper::UpdateHybridsVersionsFileHelper.get_js_version_for_hybrid_common_version(new_phc_version, github_token)
        UI.message("Obtained purchases-js version #{new_js_version} for PHC version #{new_phc_version}")

        js_releases = Helper::GitHubHelper.get_releases_between_tags(github_token, previous_js_version, new_js_version, REPO_NAME_JS)
        platform_changelogs(js_releases, 'Web')
      end

      private_class_method def self.extract_semver_from_versions_file(version_string)
        # Check if the version is a markdown link
        if version_string.start_with?('[') && version_string.include?('](')
          # Extract the version from the markdown link
          version_string.match(/\[(.*?)\]/).captures.first
        else
          # If it's not a markdown link, assume it's already a semver
          version_string
        end
      end

      private_class_method def self.is_build_metadata(string)
        !!(string =~ PATTERN_BUILD_METADATA_ANCHORED)
      end
    end
    # rubocop:enable Metrics/ClassLength
  end
end
