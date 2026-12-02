require 'tmpdir'

describe Fastlane::Actions::BumpPhcVersionAction do
  describe '#run' do
    let(:mock_github_pr_token) { 'mock-github-pr-token' }
    let(:mock_github_token) { 'mock-github-token' }
    let(:mock_repo_name) { 'mock-repo-name' }
    let(:editor) { 'vim' }
    let(:auto_generated_changelog) { 'mock-auto-generated-changelog' }
    let(:edited_changelog) { 'mock-edited-changelog' }
    let(:current_version) { '1.12.0' }
    let(:base_branch) { 'main' }
    let(:new_version) { '1.13.0' }
    let(:new_branch_name) { 'bump-phc/1.13.0' }
    let(:labels) { ['pr:phc_dependencies'] }

    before do
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('')
    end

    it 'names the bump branch after the SDK folder' do
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('cordova/')
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(false)
      allow(Fastlane::Actions).to receive(:git_branch).and_return(base_branch)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:commit_changes_and_push_current_branch)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with('bump-phc/cordova/1.13.0', mock_github_pr_token)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_new_branch_and_checkout)
        .with('bump-phc/cordova/1.13.0')
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with(anything, anything, mock_repo_name, base_branch, 'bump-phc/cordova/1.13.0', mock_github_pr_token, labels: labels, team_reviewers: [], enable_auto_merge: false, slack_url: nil)

      Fastlane::Actions::BumpPhcVersionAction.run(
        current_version: current_version,
        next_version: new_version,
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        files_to_update: {},
        open_pr: true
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
        Fastlane::Actions::BumpPhcVersionAction.run(
          current_version: current_version,
          repo_name: mock_repo_name,
          github_pr_token: mock_github_pr_token,
          github_token: mock_github_token
        )
      end
    end

    it 'calls all the appropriate methods with appropriate parameters' do
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return(new_version)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with(new_branch_name, mock_github_pr_token)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_new_branch_and_checkout)
        .with(new_branch_name)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
        .with(current_version, new_version, { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] }, {}, {})
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:commit_changes_and_push_current_branch)
        .with("Version bump for #{new_version}")
        .once
      message = "Updates purchases-hybrid-common to 1.13.0"
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with(message, message, mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, team_reviewers: [], enable_auto_merge: false, slack_url: nil)
        .once

      Fastlane::Actions::BumpPhcVersionAction.run(
        current_version: current_version,
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        files_to_update: { './test_file.sh' => ['{x}'], './test_file2.rb' => ['{x}'] },
        open_pr: true
      )
    end

    it 'fails if selected no during prompt validating current branch' do
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(false)
      expect do
        Fastlane::Actions::BumpPhcVersionAction.run(
          current_version: current_version,
          repo_name: mock_repo_name,
          github_pr_token: mock_github_pr_token,
          github_token: mock_github_token,
          files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
          open_pr: true,
          next_version: new_version
        )
      end.to raise_exception(StandardError)
    end

    it 'does not prompt for branch confirmation if UI is not interactive' do
      setup_stubs

      Fastlane::Actions::BumpPhcVersionAction.run(
        current_version: current_version,
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        open_pr: true,
        next_version: new_version
      )
    end

    it 'adds automatic label to title and body' do
      setup_stubs

      message = "Updates purchases-hybrid-common to 1.13.0"
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("[AUTOMATIC BUMP] #{message}", "**This is an automatic bump.**\n\n#{message}", mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, team_reviewers: [], enable_auto_merge: false, slack_url: nil)

      Fastlane::Actions::BumpPhcVersionAction.run(
        current_version: current_version,
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        open_pr: true,
        next_version: new_version,
        automatic_release: true
      )
    end

    it 'enables auto-merge when enable_auto_merge is true' do
      setup_stubs

      message = "Updates purchases-hybrid-common to 1.13.0"
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with("[AUTOMATIC BUMP] #{message}", "**This is an automatic bump.**\n\n#{message}", mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, team_reviewers: [], enable_auto_merge: true, slack_url: nil)

      Fastlane::Actions::BumpPhcVersionAction.run(
        current_version: current_version,
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        open_pr: true,
        next_version: new_version,
        automatic_release: true,
        enable_auto_merge: true
      )
    end

    it 'does not open PR if not required' do
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return(new_version)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .never
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_new_branch_and_checkout)
        .never
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:commit_changes_and_push_current_branch)
        .never
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .never

      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
        .with(current_version, new_version, { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] }, {}, {})
        .once

      Fastlane::Actions::BumpPhcVersionAction.run(
        current_version: current_version,
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        open_pr: false
      )
    end

    it 'does not ask for version if it is passed to the function' do
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
      expect(FastlaneCore::UI).to receive(:input)
        .never
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with(new_branch_name, mock_github_pr_token)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_new_branch_and_checkout)
        .with(new_branch_name)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
        .with(current_version, new_version, { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] }, {}, {})
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:commit_changes_and_push_current_branch)
        .with("Version bump for #{new_version}")
        .once
      message = "Updates purchases-hybrid-common to #{new_version}"
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with(message, message, mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: labels, team_reviewers: [], enable_auto_merge: false, slack_url: nil)
        .once

      Fastlane::Actions::BumpPhcVersionAction.run(
        current_version: current_version,
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        open_pr: true,
        next_version: new_version
      )
    end

    it 'does not add the minor label if bump is not minor' do
      new_patch_version = '1.12.1'
      new_branch_name = 'bump-phc/1.12.1'
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(true)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(true)
      expect(FastlaneCore::UI).to receive(:input)
        .never
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with(new_branch_name, mock_github_pr_token)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_new_branch_and_checkout)
        .with(new_branch_name)
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
        .with(current_version, new_patch_version, { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] }, {}, {})
        .once
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:commit_changes_and_push_current_branch)
        .with("Version bump for #{new_patch_version}")
        .once
      message = "Updates purchases-hybrid-common to 1.12.1"
      expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
        .with(message, message, mock_repo_name, base_branch, new_branch_name, mock_github_pr_token, labels: ['pr:phc_dependencies'], team_reviewers: [], enable_auto_merge: false, slack_url: nil)
        .once

      Fastlane::Actions::BumpPhcVersionAction.run(
        current_version: current_version,
        repo_name: mock_repo_name,
        github_pr_token: mock_github_pr_token,
        github_token: mock_github_token,
        files_to_update: { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] },
        open_pr: true,
        next_version: new_patch_version
      )
    end

    it 'includes callback changes in the first commit after updating PHC' do
      setup_stubs

      Dir.mktmpdir do |directory|
        podfile = File.join(directory, 'Podfile')
        File.write(podfile, "phc_version = '#{current_version}'\nnative_ios_version = '5.1.0'\n")
        allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number).and_call_original
        callback = lambda do
          contents = File.read(podfile)
          expect(contents).to include("phc_version = '#{new_version}'")
          File.write(podfile, contents.sub("native_ios_version = '5.1.0'", "native_ios_version = '5.2.0'"))
        end
        expect(callback).to receive(:call).once.and_call_original
        expect(Fastlane::Helper::RevenuecatInternalHelper).to receive(:commit_changes_and_push_current_branch).once do
          expect(File.read(podfile)).to eq("phc_version = '#{new_version}'\nnative_ios_version = '5.2.0'\n")
        end

        configuration = FastlaneCore::Configuration.create(
          described_class.available_options,
          current_version: current_version,
          next_version: new_version,
          repo_name: mock_repo_name,
          github_pr_token: mock_github_pr_token,
          files_to_update: { podfile => ["phc_version = '{x}'"] },
          open_pr: true,
          before_commit: callback
        )
        described_class.run(configuration)
      end
    end

    it 'does not commit, push, or open a PR when the callback fails' do
      setup_stubs
      expect(Fastlane::Helper::RevenuecatInternalHelper).not_to receive(:commit_changes_and_push_current_branch)
      expect(Fastlane::Helper::RevenuecatInternalHelper).not_to receive(:create_pr)

      expect do
        described_class.run(
          current_version: current_version,
          next_version: new_version,
          repo_name: mock_repo_name,
          github_pr_token: mock_github_pr_token,
          files_to_update: { './test_file.sh' => ['{x}'], './test_file2.rb' => ['{x}'] },
          open_pr: true,
          before_commit: -> { raise 'Native pin update failed' }
        )
      end.to raise_error('Native pin update failed')
    end

    it 'runs the callback for a local bump without opening a PR' do
      setup_stubs
      callback = instance_double(Proc)
      expect(callback).to receive(:call).once
      expect(Fastlane::Helper::RevenuecatInternalHelper).not_to receive(:validate_local_config_status_for_bump)
      expect(Fastlane::Helper::RevenuecatInternalHelper).not_to receive(:commit_changes_and_push_current_branch)
      expect(Fastlane::Helper::RevenuecatInternalHelper).not_to receive(:create_pr)

      described_class.run(
        current_version: current_version,
        next_version: new_version,
        files_to_update: { './test_file.sh' => ['{x}'], './test_file2.rb' => ['{x}'] },
        open_pr: false,
        before_commit: callback
      )
    end

    def setup_stubs
      allow(FastlaneCore::UI).to receive(:interactive?).and_return(false)
      allow(FastlaneCore::UI).to receive(:input).with('New version number: ').and_return(new_version)
      allow(FastlaneCore::UI).to receive(:confirm).with(anything).and_return(false)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:validate_local_config_status_for_bump)
        .with('bump-phc/1.13.0', mock_github_pr_token)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_new_branch_and_checkout)
        .with(new_branch_name)
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:replace_version_number)
        .with(current_version, new_version, { "./test_file.sh" => ['{x}'], "./test_file2.rb" => ['{x}'] }, {}, {})
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:commit_changes_and_push_current_branch)
        .with("Version bump for #{new_version}")
      message = "Updates purchases-hybrid-common to 1.13.0"
      allow(Fastlane::Helper::RevenuecatInternalHelper).to receive(:create_pr)
    end
  end

  describe '#available_options' do
    it 'has correct number of options' do
      expect(Fastlane::Actions::BumpPhcVersionAction.available_options.size).to eq(10)
    end
  end
end
