describe Fastlane::Actions::DetermineNextVersionUsingLabelsAction do
  describe '#run' do
    let(:mock_repo_name) { 'mock-repo-name' }
    let(:mock_github_token) { 'mock-github-token' }
    let(:new_version) { '1.13.0' }
    let(:current_version) { '1.12.0' }

    it 'calls all the appropriate methods with appropriate parameters' do
      expect(Fastlane::Helper::VersioningHelper).to receive(:determine_next_version_using_labels)
        .with(mock_repo_name, mock_github_token, 3, false, current_version, fallback_pr_lookup: nil)
        .and_return(new_version)
        .once

      calculated_version = Fastlane::Actions::DetermineNextVersionUsingLabelsAction.run(
        repo_name: mock_repo_name,
        github_token: mock_github_token,
        github_rate_limit: 3,
        current_version: current_version
      )
      expect(calculated_version).to eq(new_version)
    end

    it 'forwards fallback_pr_lookup when enabled' do
      expect(Fastlane::Helper::VersioningHelper).to receive(:determine_next_version_using_labels)
        .with(mock_repo_name, mock_github_token, 3, false, current_version, fallback_pr_lookup: true)
        .and_return(new_version)
        .once

      Fastlane::Actions::DetermineNextVersionUsingLabelsAction.run(
        repo_name: mock_repo_name,
        github_token: mock_github_token,
        github_rate_limit: 3,
        current_version: current_version,
        fallback_pr_lookup: true
      )
    end
  end

  describe '#available_options' do
    it 'falls back to the PR in the commit subject by default' do
      option = described_class.available_options.find { |available_option| available_option.key == :fallback_pr_lookup }
      expect(option.default_value).to be(true)
    end

    it 'has correct number of options' do
      expect(Fastlane::Actions::DetermineNextVersionUsingLabelsAction.available_options.size).to eq(5)
    end
  end
end
