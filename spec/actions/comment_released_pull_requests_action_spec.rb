describe Fastlane::Actions::CommentReleasedPullRequestsAction do
  describe '#run' do
    let(:github_token) { 'mock-github-token' }
    let(:marker) { '<!-- released-in: ios/5.113.0 -->' }
    let(:comment_body) { "Released in [ios/5.113.0](https://github.com/RevenueCat/purchases-ios/releases/tag/5.113.0)\n#{marker}" }

    def run_action(dry_run: false)
      described_class.run(version: '5.113.0', repo_name: 'purchases', public_repo_name: 'purchases-ios',
                          github_token: github_token, github_rate_limit: 0, dry_run: dry_run)
    end

    def stub_comments(pr_number, pages)
      pages.each_with_index do |bodies, index|
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(http_method: 'GET', path: "/repos/RevenueCat/purchases/issues/#{pr_number}/comments?per_page=100&page=#{index + 1}"))
          .and_return(json: bodies.map { |body| { 'body' => body } })
      end
    end

    def expect_comment(pr_number)
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'POST', path: "/repos/RevenueCat/purchases/issues/#{pr_number}/comments", body: { body: comment_body }))
    end

    before do
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_for_version).with('5.113.0').and_return('ios/5.113.0')
      allow(Fastlane::Actions).to receive(:sh).with('git', 'rev-parse', 'HEAD', 'ios/5.113.0^{commit}', log: false).and_return("#{'a' * 40}\n#{'a' * 40}\n")
      allow(Fastlane::Helper::VersioningHelper).to receive(:released_pull_request_numbers)
        .with('purchases', github_token, 0, '5.113.0').and_return([268, 363])
    end

    it 'fails without commenting when HEAD is not the release tag' do
      allow(Fastlane::Actions).to receive(:sh).with('git', 'rev-parse', 'HEAD', 'ios/5.113.0^{commit}', log: false).and_return("#{'b' * 40}\n#{'a' * 40}\n")
      expect(Fastlane::Helper::VersioningHelper).not_to receive(:released_pull_request_numbers)

      expect { run_action }.to raise_error(FastlaneCore::Interface::FastlaneError, %r{Check out ios/5.113.0})
    end

    it 'comments the release on each PR it includes' do
      stub_comments(268, [['Nice']])
      stub_comments(363, [[]])
      expect_comment(268)
      expect_comment(363)

      run_action
    end

    it 'skips PRs that already have the comment, on any page' do
      stub_comments(268, [Array.new(100, 'Nice'), [comment_body]])
      stub_comments(363, [[]])
      expect_comment(363)
      expect(Fastlane::Helper::GitHubHelper).not_to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'POST', path: '/repos/RevenueCat/purchases/issues/268/comments'))

      run_action
    end

    it 'comments nothing in a dry run' do
      expect(Fastlane::Helper::GitHubHelper).not_to receive(:github_api_call_with_retry)

      run_action(dry_run: true)
    end
  end

  describe '#available_options' do
    it 'has correct number of options' do
      expect(described_class.available_options.size).to eq(6)
    end
  end
end
