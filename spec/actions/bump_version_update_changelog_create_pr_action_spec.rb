describe Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction do
  describe '#run' do
    let(:mock_github_pr_token) { 'mock-github-pr-token' }
    let(:mock_github_token) { 'mock-github-token' }
    let(:mock_repo_name) { 'mock-repo-name' }
    let(:mock_changelog_latest_path) { './fake-changelog-latest-path/CHANGELOG.latest.md' }
    let(:mock_changelog_path) { './fake-changelog-path/CHANGELOG.md' }
    let(:editor) { 'vim' }
    let(:auto_generated_changelog) { 'mock-auto-generated-changelog' }
    let(:edited_changelog) { 'mock-edited-changelog' }
    let(:current_version) { '1.12.0' }
    let(:base_branch) { 'main' }
    let(:new_version) { '1.13.0' }
    let(:new_branch_name) { 'release/1.13.0' }
    let(:labels) { ['pr:next_release'] }
    let(:hybrid_common_version) { '4.5.3' }
    let(:versions_file_path) { '../VERSIONS.md' }

    before do
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('')
    end

    it 'names the release branch and PR after the release tag of the SDK folder' do
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('cordova/')
      allow(Fastlane::Actions).to receive(:git_branch).and_return(base_branch)
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(false)
      allow(File).to receive(:read).with(mock_changelog_latest_path).and_return(edited_changelog)
      allow(Fastlane::Helper::GitHubHelper).to receive(:check_authentication_and_rate_limits)
        .and_return({ authenticated: true, rate_limit_remaining: 5000 })
      allow(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog).and_return(auto_generated_changelog)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:write_changelog)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:attach_changelog_to_main)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:commit_changes_and_push_current_branch)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with('release/cordova/1.13.0', mock_github_pr_token)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_new_branch_and_checkout)
        .with('release/cordova/1.13.0')
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("Release cordova/1.13.0", edited_changelog, mock_repo_name, base_branch, 'release/cordova/1.13.0', mock_github_pr_token, labels: labels, enable_auto_merge: false, slack_url: nil)

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        next_version: new_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: {},
        files_to_update_without_prerelease_modifiers: {},
        files_to_update_on_latest_stable_releases: {},
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        is_prerelease: false
      )
    end

    it 'fails if version is invalid' do
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return('')

      expect(FastlaneCore::UI).to receive(:user_error!)
        .with('Version number cannot be empty')
        .once
        .and_throw(:expected_error)

      catch :expected_error do
        Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
          current_version: current_version,
          changelog_latest_path: mock_changelog_latest_path,
          changelog_path: mock_changelog_path,
          repo_name: mock_repo_name,
          github_pr_token: mock_github_pr_token,
          github_token: mock_github_token,
          editor: editor
        )
      end
    end

    it 'calls all the appropriate methods with appropriate parameters' do
      allow(Fastlane::Actions).to receive(:git_branch).and_return(base_branch)
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return(new_version)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
      allow(File).to receive(:read).with(mock_changelog_latest_path).and_return(edited_changelog)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with('release/1.13.0', mock_github_pr_token)
        .once
      allow(Fastlane::Helper::GitHubHelper).to receive(:check_authentication_and_rate_limits)
        .with(mock_github_token)
        .and_return({ authenticated: true, rate_limit_remaining: 5000 })
      expect(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog)
        .with(mock_repo_name, mock_github_token, 3, false, nil, nil, new_version, filter_labels: nil, exclude_labels: nil, include_purchases_js: nil, fallback_pr_lookup: nil)
        .and_return(auto_generated_changelog)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:edit_changelog)
        .with(auto_generated_changelog, mock_changelog_latest_path, editor)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_new_branch_and_checkout)
        .with(new_branch_name)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
        .with(current_version,
              new_version,
              { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
              { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
              { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] })
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:attach_changelog_to_main)
        .with(new_version, mock_changelog_latest_path, mock_changelog_path)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:commit_changes_and_push_current_branch)
        .with("Version bump for #{new_version}")
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("Release 1.13.0", edited_changelog, mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: false, slack_url: nil)
        .once

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        is_prerelease: false
      )
    end

    it 'calls all the appropriate methods with appropriate parameters in dry run mode' do
      allow(Fastlane::Actions).to receive(:git_branch).and_return(base_branch)
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return(new_version)
      allow(File).to receive(:read).with(mock_changelog_latest_path).and_return(edited_changelog)
      allow(Fastlane::Helper::GitHubHelper).to receive(:check_authentication_and_rate_limits)
        .with(mock_github_token)
        .and_return({ authenticated: true, rate_limit_remaining: 5000 })
      expect(FastlaneCore::UI).not_to receive(:confirm)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with('release/1.13.0', mock_github_pr_token)
        .once
      expect(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog)
        .with(mock_repo_name, mock_github_token, 3, false, nil, nil, new_version, filter_labels: nil, exclude_labels: nil, include_purchases_js: nil, fallback_pr_lookup: nil)
        .and_return(auto_generated_changelog)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:edit_changelog)
        .with(auto_generated_changelog, mock_changelog_latest_path, editor)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to_not(receive(:create_new_branch_and_checkout))
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
        .with(current_version,
              new_version,
              { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
              { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
              { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] })
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:attach_changelog_to_main)
        .with(new_version, mock_changelog_latest_path, mock_changelog_path)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to_not(receive(:commit_changes_and_push_current_branch))
      expect(Fastlane::Helper::RevenuecatInternalHelper).to_not(receive(:create_pr))

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        is_prerelease: false,
        dry_run: true
      )
    end

    it 'generates changelog with appropriate parameters when bumping a hybrid SDK' do
      setup_stubs
      expect(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog)
        .with(mock_repo_name, mock_github_token, 3, false, hybrid_common_version, versions_file_path, new_version, filter_labels: nil, exclude_labels: nil, include_purchases_js: nil, fallback_pr_lookup: nil)
        .and_return(auto_generated_changelog)
        .once

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        hybrid_common_version: hybrid_common_version,
        versions_file_path: versions_file_path,
        is_prerelease: false
      )
    end

    it 'forwards fallback_pr_lookup to auto_generate_changelog when enabled' do
      setup_stubs
      expect(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog)
        .with(mock_repo_name, mock_github_token, 3, false, nil, nil, new_version, filter_labels: nil, exclude_labels: nil, include_purchases_js: nil, fallback_pr_lookup: true)
        .and_return(auto_generated_changelog)
        .once

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        is_prerelease: false,
        fallback_pr_lookup: true
      )
    end

    context 'when omit_pr_references_in_changelog_files is set' do
      let(:changelog_with_pr_references) { '* Fix foo (#12) via Jane Doe (@jane)' }
      let(:changelog_without_pr_references) { '* Fix foo via Jane Doe (@jane)' }

      before do
        setup_stubs
        expect(Fastlane::Helper::VersioningHelper).not_to receive(:auto_generate_changelog)
        expect(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog_variants)
          .with(mock_repo_name, mock_github_token, 3, false, nil, nil, new_version, filter_labels: nil, exclude_labels: nil, include_purchases_js: nil, fallback_pr_lookup: nil)
          .and_return({ with_pr_references: changelog_with_pr_references, without_pr_references: changelog_without_pr_references })
          .once
      end

      def run_action
        Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
          current_version: current_version,
          changelog_latest_path: mock_changelog_latest_path,
          changelog_path: mock_changelog_path,
          files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
          files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
          files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
          repo_name: mock_repo_name,
          github_pr_token: mock_github_pr_token,
          github_token: mock_github_token,
          github_rate_limit: 3,
          editor: editor,
          is_prerelease: false,
          omit_pr_references_in_changelog_files: true
        )
      end

      it 'writes the changelog without PR references and keeps them in the PR body' do
        expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:write_changelog)
          .with(changelog_without_pr_references, mock_changelog_latest_path)
          .once
        expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
          .with("Release 1.13.0", changelog_with_pr_references, mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: false, slack_url: nil)
          .once

        run_action
      end

      it 'uses the edited changelog as the PR body when interactive' do
        allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
        allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
        expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:edit_changelog)
          .with(changelog_without_pr_references, mock_changelog_latest_path, editor)
          .once
        expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
          .with("Release 1.13.0", edited_changelog, mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: false, slack_url: nil)
          .once

        run_action
      end
    end

    it 'writes linked notes to the changelog and uses them in the release PR when a public repo is configured' do
      setup_stubs
      allow(FastlaneCore::UI).to receive(:important).and_call_original
      linked_changelog = '* Fix foo ([`abc1234`](https://github.com/RevenueCat/mock-public-repo/commit/abc1234)) via Jane Doe (@jane) ([RevenueCat/mock-repo-name#12](https://github.com/RevenueCat/mock-repo-name/pull/12))'
      allow(File).to receive(:read).with(mock_changelog_latest_path).and_return("#{linked_changelog}\n")
      expect(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog)
        .with(mock_repo_name, mock_github_token, 3, false, nil, nil, new_version, filter_labels: nil, exclude_labels: nil, include_purchases_js: nil, fallback_pr_lookup: nil,
              public_repo_name: 'mock-public-repo')
        .and_return(linked_changelog)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:write_changelog).with(linked_changelog, mock_changelog_latest_path)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("Release 1.13.0", "#{linked_changelog}\n", mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: false, slack_url: nil)

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        public_repo_name: 'mock-public-repo',
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        is_prerelease: false,
        omit_pr_references_in_changelog_files: true
      )
      expect(FastlaneCore::UI).to have_received(:important).with(/public_repo_name takes precedence over omit_pr_references_in_changelog_files/).once
    end

    it 'writes the changelog and opens the release PR while a public export is pending' do
      setup_stubs
      sha = 'd' * 40
      commit_message = 'A change waiting for Copybara'
      commit = { 'sha' => sha, 'commit' => { 'author' => { 'name' => 'Jane Doe' }, 'message' => commit_message } }
      allow(Fastlane::Actions).to receive(:sh).with('git fetch --tags -f')
      allow(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog)
        .with(mock_repo_name, mock_github_token, 3, false, nil, nil, new_version, filter_labels: nil, exclude_labels: nil, include_purchases_js: nil, fallback_pr_lookup: nil, public_repo_name: 'mock-public-repo')
        .and_call_original
      allow(Fastlane::Helper::VersioningHelper).to receive(:latest_version_number_smaller_than).with(new_version, include_prereleases: false).and_return(current_version)
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_commits_since_old_version).with(mock_github_token, current_version, mock_repo_name).and_return([commit])
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_resp_items_for_sha)
        .with(sha, mock_github_token, 3, mock_repo_name, base_branch, fallback_commit_message: nil)
        .and_return([])
      allow(Open3).to receive(:capture3).and_return(['', '', instance_double(Process::Status, success?: true)])
      expected_notes = "### 🔄 Other Changes\n* #{commit_message} via Jane Doe"
      allow(File).to receive(:read).with(mock_changelog_latest_path).and_return("#{expected_notes}\n")
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:write_changelog).with(expected_notes, mock_changelog_latest_path)

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        public_repo_name: 'mock-public-repo',
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        is_prerelease: false
      )

      expect(Fastlane::Helper::RevenuecatInternalHelper).to have_received(:attach_changelog_to_main)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to have_received(:create_pr)
        .with("Release 1.13.0", "#{expected_notes}\n", mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: false, slack_url: nil)
    end

    it 'fails if selected no during prompt validating current branch' do
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(false)
      expect do
        Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
          current_version: current_version,
          changelog_latest_path: mock_changelog_latest_path,
          changelog_path: mock_changelog_path,
          files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
          files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
          files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
          repo_name: mock_repo_name,
          github_pr_token: mock_github_pr_token,
          github_token: mock_github_token,
          github_rate_limit: 3,
          editor: editor,
          is_prerelease: false
        )
      end.to raise_exception(StandardError)
    end

    it 'does not prompt for branch confirmation if UI is not interactive' do
      setup_stubs

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        is_prerelease: false
      )
    end

    it 'does not edit changelog if UI is not interactive' do
      setup_stubs

      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:write_changelog)
        .with(auto_generated_changelog, mock_changelog_latest_path)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to_not(receive(:edit_changelog)
                                                                  .with(auto_generated_changelog, mock_changelog_latest_path, editor))
      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        is_prerelease: false
      )
    end

    it 'adds automatic label to title and body' do
      setup_stubs

      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("[AUTOMATIC] Release 1.13.0", "**This is an automatic release.**\n\nmock-edited-changelog", mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: false, slack_url: nil)

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        automatic_release: true,
        is_prerelease: false
      )
    end

    it 'enables auto-merge when auto_merge is true' do
      setup_stubs

      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("Release 1.13.0", edited_changelog, mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: true, slack_url: nil)
        .once

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        enable_auto_merge: true,
        is_prerelease: false
      )
    end

    it 'does not enable auto-merge by default' do
      setup_stubs

      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("Release 1.13.0", edited_changelog, mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: false, slack_url: nil)
        .once

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        is_prerelease: false
      )
    end

    it 'does not enable auto-merge in dry run mode even if auto_merge is true' do
      setup_stubs

      expect(Fastlane::Helper::GitHubHelper).not_to receive(:enable_auto_merge)

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        enable_auto_merge: true,
        dry_run: true,
        is_prerelease: false
      )
    end

    it 'enables auto-merge on automatic releases when both flags are set' do
      setup_stubs

      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("[AUTOMATIC] Release 1.13.0", "**This is an automatic release.**\n\nmock-edited-changelog", mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: true, slack_url: nil)
        .once

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        automatic_release: true,
        enable_auto_merge: true,
        is_prerelease: false
      )
    end

    it 'fails trying to append a nil PHC version' do
      hybrid_common_version_provided = nil
      expected_error = "Cannot append a nil PHC version."

      test_fails_to_append_incorrect_phc_version(hybrid_common_version_provided, expected_error)
    end

    it 'fails trying to append a blank PHC version' do
      hybrid_common_version_provided = " "
      expected_error = "Cannot append a blank PHC version."

      test_fails_to_append_incorrect_phc_version(hybrid_common_version_provided, expected_error)
    end

    it 'fails if append_phc_version_if_next_version_is_not_prerelease is true and provided version metadata does not match - interactive' do
      interactive = true
      append_phc_version_if_next_version_is_not_prerelease = true
      mismatched_metadata = "some.metadata"

      test_fails_appending_phc_version(
        interactive,
        append_phc_version_if_next_version_is_not_prerelease,
        mismatched_metadata
      )
    end

    it 'fails if append_phc_version_if_next_version_is_not_prerelease is true and provided version has + but no metadata - interactive' do
      interactive = true
      append_phc_version_if_next_version_is_not_prerelease = true
      mismatched_metadata = "" # Empty on purpose

      test_fails_appending_phc_version(
        interactive,
        append_phc_version_if_next_version_is_not_prerelease,
        mismatched_metadata
      )
    end

    it 'fails if append_phc_version_if_next_version_is_not_prerelease is true and provided version metadata does not match - non-interactive' do
      interactive = false
      append_phc_version_if_next_version_is_not_prerelease = true
      mismatched_metadata = "some.metadata"

      test_fails_appending_phc_version(
        interactive,
        append_phc_version_if_next_version_is_not_prerelease,
        mismatched_metadata
      )
    end

    it 'fails if append_phc_version_if_next_version_is_not_prerelease is true and provided version has + but no metadata - non-interactive' do
      interactive = false
      append_phc_version_if_next_version_is_not_prerelease = true
      mismatched_metadata = "" # Empty on purpose

      test_fails_appending_phc_version(
        interactive,
        append_phc_version_if_next_version_is_not_prerelease, mismatched_metadata
      )
    end

    it 'appends the PHC version automatically if append_phc_version_if_next_version_is_not_prerelease is true and provided version lacks metadata - interactive' do
      interactive = true
      append_phc_version_if_next_version_is_not_prerelease = true
      # We are providing new_version, without PHC appended as metadata
      new_version_provided = new_version
      expected_version = "#{new_version}+#{hybrid_common_version}"

      test_actual_version(
        interactive,
        false,
        new_version_provided,
        append_phc_version_if_next_version_is_not_prerelease,
        expected_version
      )
    end

    it 'succeeds if append_phc_version_if_next_version_is_not_prerelease is true and provided version metadata matches - interactive' do
      interactive = true
      append_phc_version_if_next_version_is_not_prerelease = true
      # We are providing a version with the correct PHC version already appended as metadata.
      new_version_provided = "#{new_version}+#{hybrid_common_version}"
      expected_version = new_version_provided

      test_actual_version(
        interactive,
        false,
        new_version_provided,
        append_phc_version_if_next_version_is_not_prerelease,
        expected_version,
        -> { expect(FastlaneCore::UI).to receive(:important).with("Not appending PHC version, because new version already contains build metadata.") }
      )
    end

    it 'appends the PHC version automatically if append_phc_version_if_next_version_is_not_prerelease is true and provided version lacks metadata - non-interactive' do
      interactive = false
      append_phc_version_if_next_version_is_not_prerelease = true
      # We are providing new_version, without PHC appended as metadata
      new_version_provided = new_version
      expected_version = "#{new_version}+#{hybrid_common_version}"

      test_actual_version(
        interactive,
        false,
        new_version_provided,
        append_phc_version_if_next_version_is_not_prerelease,
        expected_version
      )
    end

    it 'succeeds if append_phc_version_if_next_version_is_not_prerelease is true and provided version metadata matches - non-interactive' do
      interactive = false
      append_phc_version_if_next_version_is_not_prerelease = true
      # We are providing a version with the correct PHC version already appended as metadata
      new_version_provided = "#{new_version}+#{hybrid_common_version}"
      expected_version = new_version_provided

      test_actual_version(
        interactive,
        false,
        new_version_provided,
        append_phc_version_if_next_version_is_not_prerelease,
        expected_version,
        -> { expect(FastlaneCore::UI).to receive(:important).with("Not appending PHC version, because new version already contains build metadata.") }
      )
    end

    it 'does not add phc version if next version is pre-release - interactive' do
      interactive = true
      append_phc_version_if_next_version_is_not_prerelease = true
      # We are providing a pre-release version
      new_version_provided = "1.2.3-alpha.1"
      expected_version = new_version_provided

      test_actual_version(
        interactive,
        false,
        new_version_provided,
        append_phc_version_if_next_version_is_not_prerelease,
        expected_version,
        -> { expect(FastlaneCore::UI).to receive(:important).with("Not appending PHC version, because new version is a pre-release version.") }
      )
    end

    it 'does not add phc version if next version is pre-release - non-interactive' do
      interactive = false
      append_phc_version_if_next_version_is_not_prerelease = true
      # We are providing a pre-release version
      new_version_provided = "1.2.3-alpha.1"
      expected_version = new_version_provided

      test_actual_version(
        interactive,
        false,
        new_version_provided,
        append_phc_version_if_next_version_is_not_prerelease,
        expected_version,
        -> { expect(FastlaneCore::UI).to receive(:important).with("Not appending PHC version, because new version is a pre-release version.") }
      )
    end

    it 'does not add phc version if is_prerelease is true - interactive' do
      interactive = true
      append_phc_version_if_next_version_is_not_prerelease = true
      # We are providing a version which is not pre-release
      new_version_provided = "1.2.3"
      expected_version = new_version_provided

      test_actual_version(
        interactive,
        true,
        new_version_provided,
        append_phc_version_if_next_version_is_not_prerelease,
        expected_version,
        -> { expect(FastlaneCore::UI).to receive(:important).with("Not appending PHC version, because is_prerelease is true.") }
      )
    end

    it 'does not add phc version if is_prerelease is true - interactive' do
      interactive = false
      append_phc_version_if_next_version_is_not_prerelease = true
      # We are providing a version which is not pre-release
      new_version_provided = "1.2.3"
      expected_version = new_version_provided

      test_actual_version(
        interactive,
        true,
        new_version_provided,
        append_phc_version_if_next_version_is_not_prerelease,
        expected_version,
        -> { expect(FastlaneCore::UI).to receive(:important).with("Not appending PHC version, because is_prerelease is true.") }
      )
    end

    it 'does not ask to append a PHC version if hybrid_common_version is nil' do
      test_does_not_ask_to_append_phc_version(nil)
    end

    it 'does not ask to append a PHC version if hybrid_common_version is blank' do
      test_does_not_ask_to_append_phc_version(" ")
    end

    def test_fails_to_append_incorrect_phc_version(hybrid_common_version_provided, expected_error)
      allow(Fastlane::Actions).to receive(:git_branch).and_return(base_branch)
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return(new_version)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
      allow(File).to receive(:read).with(mock_changelog_latest_path).and_return(edited_changelog)

      expect(FastlaneCore::UI).to receive(:user_error!)
        .with(expected_error)
        .once
        .and_throw(:expected_error)

      catch(:expected_error) do
        Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
          current_version: current_version,
          changelog_latest_path: mock_changelog_latest_path,
          changelog_path: mock_changelog_path,
          repo_name: mock_repo_name,
          github_pr_token: mock_github_pr_token,
          github_token: mock_github_token,
          editor: editor,
          hybrid_common_version: hybrid_common_version_provided,
          is_prerelease: false,
          append_phc_version_if_next_version_is_not_prerelease: true
        )
      end
    end

    def test_does_not_fail_trying_to_append_phc_version_if_new_version_is_prerelease(is_prerelease, new_version_provided)
      allow(Fastlane::Actions).to receive(:git_branch).and_return(base_branch)
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return(new_version_provided)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
      allow(File).to receive(:read).with(mock_changelog_latest_path).and_return(edited_changelog)

      expect(FastlaneCore::UI).not_to receive(:user_error!)

      catch(:expected_error) do
        Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
          current_version: current_version,
          changelog_latest_path: mock_changelog_latest_path,
          changelog_path: mock_changelog_path,
          repo_name: mock_repo_name,
          github_pr_token: mock_github_pr_token,
          github_token: mock_github_token,
          editor: editor,
          hybrid_common_version: hybrid_common_version,
          is_prerelease: is_prerelease,
          append_phc_version_if_next_version_is_not_prerelease: true
        )
      end
    end

    def test_does_not_ask_to_append_phc_version(hybrid_common_version)
      allow(Fastlane::Actions).to receive(:git_branch).and_return(base_branch)
      allow(Fastlane::Helper::GitHubHelper).to receive(:check_authentication_and_rate_limits)
        .with(mock_github_token)
        .and_return({ authenticated: true, rate_limit_remaining: 5000 })
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return(new_version)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
      allow(File).to receive(:read).with(mock_changelog_latest_path).and_return(edited_changelog)
      allow(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog)
        .with(mock_repo_name, mock_github_token, 3, false, hybrid_common_version, nil, new_version, filter_labels: nil, exclude_labels: nil, include_purchases_js: nil, fallback_pr_lookup: nil)
        .and_return(auto_generated_changelog)
        .once
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:edit_changelog)
        .with(auto_generated_changelog, mock_changelog_latest_path, editor)
        .once
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with(new_branch_name, mock_github_pr_token)
        .once
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
        .with(current_version,
              new_version,
              { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
              { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
              { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] })
        .once
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:attach_changelog_to_main)
        .with(new_version, mock_changelog_latest_path, mock_changelog_path)
        .once
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("Release #{new_version}", edited_changelog, mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: false, slack_url: nil)
        .once

      expect(FastlaneCore::UI).not_to receive(:confirm)
        .with("Would you like to append the PHC version (+#{hybrid_common_version})?")

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        hybrid_common_version: hybrid_common_version,
        is_prerelease: false,
        append_phc_version_if_next_version_is_not_prerelease: nil
      )
    end

    def test_actual_version(interactive, is_prerelease, new_version_provided, append_phc_version_if_next_version_is_not_prerelease, expected_version, additional_assertions = nil)
      new_branch_name = "release/#{expected_version}"
      allow(Fastlane::Actions).to receive(:git_branch).and_return(base_branch)
      allow(Fastlane::Helper::GitHubHelper).to receive(:check_authentication_and_rate_limits)
        .with(mock_github_token)
        .and_return({ authenticated: true, rate_limit_remaining: 5000 })
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(interactive)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return(new_version_provided) if interactive
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
      allow(FastlaneCore::UI).to receive(:important).with(anything)
      allow(File).to receive(:read).with(mock_changelog_latest_path).and_return(edited_changelog)
      allow(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog)
        .with(mock_repo_name, mock_github_token, 3, is_prerelease, hybrid_common_version, nil, expected_version, filter_labels: nil, exclude_labels: nil, include_purchases_js: nil, fallback_pr_lookup: nil)
        .and_return(auto_generated_changelog)
        .once
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:write_changelog)
        .with(auto_generated_changelog, mock_changelog_latest_path)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:edit_changelog)
        .with(auto_generated_changelog, mock_changelog_latest_path, editor)
        .once

      expect(FastlaneCore::UI).not_to receive(:confirm)
        .with("Would you like to append the PHC version (+#{hybrid_common_version})?")
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with(new_branch_name, mock_github_pr_token)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
        .with(current_version,
              expected_version,
              { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
              { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
              { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] })
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:attach_changelog_to_main)
        .with(expected_version, mock_changelog_latest_path, mock_changelog_path)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("Release #{expected_version}", edited_changelog, mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, enable_auto_merge: false, slack_url: nil)
        .once

      if additional_assertions
        additional_assertions.call
      end

      Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
        current_version: current_version,
        next_version: interactive ? nil : new_version_provided,
        changelog_latest_path: mock_changelog_latest_path,
        changelog_path: mock_changelog_path,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        files_to_update_without_prerelease_modifiers: { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
        files_to_update_on_latest_stable_releases: { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] },
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        github_rate_limit: 3,
        editor: editor,
        hybrid_common_version: hybrid_common_version,
        is_prerelease: is_prerelease,
        append_phc_version_if_next_version_is_not_prerelease: append_phc_version_if_next_version_is_not_prerelease
      )
    end

    def test_fails_appending_phc_version(interactive, append_phc_version_if_next_version_is_not_prerelease, mismatched_metadata)
      allow(Fastlane::Actions).to receive(:git_branch).and_return(base_branch)
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(interactive)
      # We are providing a version with metadata that doesn't match the PHC version
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return("#{new_version}+#{mismatched_metadata}")
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)

      expect(FastlaneCore::UI).not_to receive(:confirm)
        .with("Would you like to append the PHC version (+#{hybrid_common_version})?")
      expect(FastlaneCore::UI).to receive(:user_error!)
        .with("Asked to append PHC version (+#{hybrid_common_version}), but the provided version (#{new_version}+#{mismatched_metadata}) already has metadata (+#{mismatched_metadata}).")
        .once
        .and_throw(:expected_error)

      catch(:expected_error) do
        Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.run(
          current_version: current_version,
          changelog_latest_path: mock_changelog_latest_path,
          changelog_path: mock_changelog_path,
          repo_name: mock_repo_name,
          github_pr_token: mock_github_pr_token,
          github_token: mock_github_token,
          github_rate_limit: 3,
          editor: editor,
          hybrid_common_version: hybrid_common_version,
          is_prerelease: false,
          append_phc_version_if_next_version_is_not_prerelease: append_phc_version_if_next_version_is_not_prerelease
        )
      end
    end

    def setup_stubs
      allow(Fastlane::Actions).to receive(:git_branch).and_return(base_branch)
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(false)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return(new_version)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(false)
      allow(File).to receive(:read).with(mock_changelog_latest_path).and_return(edited_changelog)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with('release/1.13.0', mock_github_pr_token)
      allow(Fastlane::Helper::GitHubHelper).to receive(:check_authentication_and_rate_limits)
        .with(mock_github_token)
        .and_return({ authenticated: true, rate_limit_remaining: 5000 })
      allow(Fastlane::Helper::VersioningHelper).to receive(:auto_generate_changelog)
        .with(mock_repo_name, mock_github_token, 3, false, nil, nil, new_version, filter_labels: nil, exclude_labels: nil, include_purchases_js: nil, fallback_pr_lookup: nil)
        .and_return(auto_generated_changelog)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:write_changelog)
        .with(auto_generated_changelog, mock_changelog_latest_path)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_new_branch_and_checkout)
        .with(new_branch_name)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
        .with(current_version,
              new_version,
              { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
              { "./test_file3.kt" => ['{x}'], "./test_file4.swift" => ['{x}'] },
              { "./test_file5.kt" => ['{x}'], "./test_file6.swift" => ['{x}'] })
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:attach_changelog_to_main)
        .with(new_version, mock_changelog_latest_path, mock_changelog_path)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:commit_changes_and_push_current_branch)
        .with("Version bump for #{new_version}")
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
    end
  end

  describe '#available_options' do
    it 'falls back to the PR in the commit subject by default' do
      option = described_class.available_options.find { |available_option| available_option.key == :fallback_pr_lookup }
      expect(option.default_value).to be(true)
    end

    it 'has correct number of options' do
      expect(Fastlane::Actions::BumpVersionUpdateChangelogCreatePrAction.available_options.size).to eq(26)
    end
  end
end
