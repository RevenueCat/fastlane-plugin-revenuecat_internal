describe Fastlane::Helper::GitHubHelper do
  describe '.verified_changelog_pr' do
    let(:sha) { 'a' * 40 }
    let(:repository) { 'RevenueCat/purchases_internal' }
    let(:selected_pr) { { 'number' => 13 } }

    def stub_pr_request(response)
      allow(described_class).to receive(:github_api_call_with_retry)
        .with(server_url: 'https://api.github.com', path: "/repos/#{repository}/pulls/13", http_method: 'GET', body: {}, api_token: 'mock-token')
        .and_return({ body: response.to_json })
    end

    it 'fetches details for a search result and verifies its merge SHA' do
      verified_pr = selected_pr.merge('merged_at' => '2026-11-24T12:00:00Z', 'merge_commit_sha' => sha)
      stub_pr_request(verified_pr)

      expect(described_class.verified_changelog_pr(selected_pr, sha, repository, 'mock-token')).to eq(verified_pr)
    end

    it 'uses a PR that already has its merge SHA without fetching it' do
      verified_pr = selected_pr.merge('merged_at' => '2026-11-24T12:00:00Z', 'merge_commit_sha' => sha)
      expect(described_class).not_to receive(:github_api_call_with_retry)

      expect(described_class.verified_changelog_pr(verified_pr, sha, repository, 'mock-token')).to eq(verified_pr)
    end

    it 'warns and omits the link when the PR merged as another commit' do
      stub_pr_request(selected_pr.merge('merged_at' => '2026-11-24T12:00:00Z', 'merge_commit_sha' => 'b' * 40))
      expect(FastlaneCore::UI).to receive(:important).with(/Could not verify .*#13.*#{sha}.*without its PR links/)

      expect(described_class.verified_changelog_pr(selected_pr, sha, repository, 'mock-token')).to be_nil
    end

    it 'fails instead of dropping the link when GitHub cannot return the PR' do
      allow(described_class).to receive(:github_api_call_with_retry) { FastlaneCore::UI.user_error!('GitHub responded with 502') }

      expect { described_class.verified_changelog_pr(selected_pr, sha, repository, 'mock-token') }
        .to raise_error(FastlaneCore::Interface::FastlaneError, 'GitHub responded with 502')
    end
  end

  describe '.get_pr_resp_items_for_sha' do
    let(:base_branch) { 'main' }
    let(:server_url) { 'https://api.github.com' }
    let(:http_method) { 'GET' }
    let(:hash) { 'a72c0435ecf71248f311900475e881cc07ac2eaf' }
    let(:github_token) { 'mock-github-token' }
    let(:get_feat_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end

    before do
      # Commits with no associated PR are the default; the specs that exercise the
      # commit-association lookup override this stub.
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(path: %r{/commits/[0-9a-f]+/pulls\z}))
        .and_return({ body: '[]' })
    end

    it 'returns items from response' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(server_url: server_url,
              path: "/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:#{base_branch}+SHA:#{hash}",
              http_method: http_method,
              body: {},
              api_token: github_token)
        .and_return(get_feat_commit_response)

      items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
        hash,
        github_token,
        0,
        'mock-repo-name',
        'main'
      )

      github_response = get_feat_commit_response
      body = JSON.parse(github_response[:body])
      expected_items = body["items"]

      expect(items).not_to be_nil
      expect(items.length).to eq(1)
      expect(items).to eq(expected_items)
    end

    it 'sleeps if passing rate limit sleep' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(server_url: server_url,
              path: "/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:#{base_branch}+SHA:#{hash}",
              http_method: http_method,
              body: {},
              api_token: github_token)
        .and_return(get_feat_commit_response)

      expect_any_instance_of(Object).to receive(:sleep).with(1).exactly(2).times

      items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
        hash,
        github_token,
        1,
        'mock-repo-name',
        'main'
      )
      expect(items).not_to be_nil
    end

    context 'when search returns empty and fallback_commit_message is provided' do
      let(:empty_search_response) { { body: '{"items": []}' } }
      let(:valid_pr_body) do
        {
          'number' => 6650,
          'title' => 'Fall back to getCustomerInfo',
          'user' => { 'login' => 'rickvdl' },
          'labels' => [{ 'name' => 'pr:fix' }],
          'merged_at' => '2026-04-22T08:12:37Z',
          'merge_commit_sha' => hash,
          'base' => { 'ref' => 'main' }
        }
      end
      let(:pr_response) { { body: valid_pr_body.to_json } }

      it 'falls back to direct PR lookup from commit message' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(empty_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/pulls/6650"))
          .and_return(pr_response)

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main',
          fallback_commit_message: "Fall back to getCustomerInfo (#6650)\n\n* individual commit 1\n* individual commit 2"
        )

        expect(items.length).to eq(1)
        expect(items.first['number']).to eq(6650)
        expect(items.first['title']).to eq('Fall back to getCustomerInfo')
      end

      it 'extracts last PR number for external contributor PRs' do
        external_pr_body = {
          'number' => 3368,
          'title' => 'Guard showInAppMessages',
          'user' => { 'login' => 'MonikaMateska' },
          'labels' => [{ 'name' => 'pr:fix' }],
          'merged_at' => '2026-04-22T08:00:00Z',
          'merge_commit_sha' => hash,
          'base' => { 'ref' => 'main' }
        }

        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(empty_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/pulls/3368"))
          .and_return({ body: external_pr_body.to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main',
          fallback_commit_message: "[EXTERNAL] fix(google): guard showInAppMessages (#3367) by @matteinn (#3368)"
        )

        expect(items.length).to eq(1)
        expect(items.first['number']).to eq(3368)
      end

      it 'returns empty when commit message has no PR number' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(empty_search_response)

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main',
          fallback_commit_message: "Some commit without a PR reference"
        )

        expect(items).to eq([])
      end

      it 'returns empty when direct PR fetch fails' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(empty_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/pulls/9999"))
          .and_raise(StandardError.new("404 Not Found"))

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main',
          fallback_commit_message: "Some feature (#9999)"
        )

        expect(items).to eq([])
      end

      it 'fails when the direct PR fetch stays rate limited' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(empty_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/pulls/6650"))
          .and_call_original
        allow(Fastlane::Helper::GitHubHelper).to receive(:sleep)
        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .and_raise(StandardError.new('GitHub responded with 403 API rate limit exceeded'))

        expect do
          Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
            hash, github_token, 0, 'mock-repo-name', 'main',
            fallback_commit_message: "Some feature (#6650)"
          )
        end.to raise_error(FastlaneCore::Interface::FastlaneError, /GitHub rate limit exceeded/)
      end

      it 'rejects PR that was never merged' do
        unmerged_pr = valid_pr_body.merge('merged_at' => nil)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(empty_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/pulls/6650"))
          .and_return({ body: unmerged_pr.to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main',
          fallback_commit_message: "Some feature (#6650)"
        )

        expect(items).to eq([])
      end

      it 'rejects PR that targets a different base branch' do
        wrong_base_pr = valid_pr_body.merge('base' => { 'ref' => 'release/5.68.0' })
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(empty_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/pulls/6650"))
          .and_return({ body: wrong_base_pr.to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main',
          fallback_commit_message: "Some feature (#6650)"
        )

        expect(items).to eq([])
      end

      it 'rejects PR whose merge commit SHA does not match' do
        wrong_sha_pr = valid_pr_body.merge('merge_commit_sha' => 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef')
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(empty_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/pulls/6650"))
          .and_return({ body: wrong_sha_pr.to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main',
          fallback_commit_message: "Some feature (#6650)"
        )

        expect(items).to eq([])
      end
    end

    # A stacked PR targets the branch below it in the stack, so a search scoped to
    # `base:main` never sees it even though merging the stack lands its squashed
    # commit on main.
    context 'when the commit came from a PR that targeted another branch' do
      let(:empty_search_response) { { body: '{"items": []}' } }
      let(:stacked_pr) do
        {
          'number' => 897,
          'title' => 'Skip test cases list in maestro tests using launch arguments',
          'user' => { 'login' => 'ajpallares' },
          'labels' => [{ 'name' => 'pr:other' }],
          'merged_at' => '2026-07-31T11:28:17Z',
          'merge_commit_sha' => hash,
          'base' => { 'ref' => 'add-maestro-e2e-test-ci-job' }
        }
      end

      before do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(empty_search_response)
      end

      it 'attributes the commit to the PR whose merge commit it is' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/commits/#{hash}/pulls"))
          .and_return({ body: [stacked_pr].to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main'
        )

        expect(items.length).to eq(1)
        expect(items.first['number']).to eq(897)
      end

      it 'does not need a fallback_commit_message' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/commits/#{hash}/pulls"))
          .and_return({ body: [stacked_pr].to_json })

        expect(Fastlane::Helper::GitHubHelper).not_to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{/pulls/\d+\z}))

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main'
        )

        expect(items.first['number']).to eq(897)
      end

      it 'ignores associated PRs whose own merge commit is not this commit' do
        # A PR merged into someone's feature branch is also associated with the
        # commits of that branch, but its merge commit lives on the feature branch
        # and gets squashed away when the outer PR merges. Only the PR GitHub merged
        # as this exact commit belongs in the changelog.
        pr_merged_into_a_feature_branch = stacked_pr.merge(
          'number' => 898,
          'merge_commit_sha' => 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef'
        )
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/commits/#{hash}/pulls"))
          .and_return({ body: [pr_merged_into_a_feature_branch, stacked_pr].to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main'
        )

        expect(items.length).to eq(1)
        expect(items.first['number']).to eq(897)
      end

      it 'ignores associated PRs that were never merged' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/commits/#{hash}/pulls"))
          .and_return({ body: [stacked_pr.merge('merged_at' => nil)].to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main'
        )

        expect(items).to eq([])
      end

      it 'returns empty when the lookup fails' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/commits/#{hash}/pulls"))
          .and_raise(StandardError.new('502 Bad Gateway'))

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main'
        )

        expect(items).to eq([])
      end

      it 'sleeps before the lookup when rate limit sleep is set' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/commits/#{hash}/pulls"))
          .and_return({ body: [stacked_pr].to_json })

        expect_any_instance_of(Object).to receive(:sleep).with(2).exactly(1).times

        Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 2, 'mock-repo-name', 'main'
        )
      end
    end

    context 'when choosing between the commit association and the search' do
      let(:associated_pr) do
        {
          'number' => 628,
          'merged_at' => '2026-12-23T14:34:57Z',
          'merge_commit_sha' => hash,
          'base' => { 'ref' => 'main' }
        }
      end

      def stub_associated_prs(pull_requests)
        allow(described_class).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/commits/#{hash}/pulls"))
          .and_return({ body: pull_requests.to_json })
      end

      def stub_search
        allow(described_class).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return({ body: { 'items' => [{ 'number' => 700 }] }.to_json })
      end

      def resolved_pr_numbers
        described_class.get_pr_resp_items_for_sha(hash, github_token, 0, 'mock-repo-name', 'main').map { |item| item['number'] }
      end

      it 'does not search when an associated PR merged as the commit' do
        stub_associated_prs([associated_pr])
        expect(described_class).not_to receive(:github_api_call_with_retry).with(hash_including(path: %r{search/issues}))

        expect(resolved_pr_numbers).to eq([628])
      end

      it 'searches when the only associated PR merged as another commit, like the earlier commits of a rebase merge' do
        stub_associated_prs([associated_pr.merge('merge_commit_sha' => 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef')])
        stub_search

        expect(resolved_pr_numbers).to eq([700])
      end

      it 'searches when several associated PRs merged as the commit' do
        stub_associated_prs([associated_pr, associated_pr.merge('number' => 629)])
        stub_search

        expect(resolved_pr_numbers).to eq([700])
      end

      it 'searches when the commit association cannot be read' do
        allow(described_class).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/repos/RevenueCat/mock-repo-name/commits/#{hash}/pulls"))
          .and_raise(StandardError.new('502 Bad Gateway'))
        stub_search

        expect(resolved_pr_numbers).to eq([700])
      end

      it 'fails without searching when the commit association stays rate limited' do
        allow(described_class).to receive(:github_api_call_with_retry).and_call_original
        allow(described_class).to receive(:sleep)
        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .and_raise(StandardError.new('GitHub responded with 403 API rate limit exceeded'))
        expect(Fastlane::Actions::GithubApiAction).not_to receive(:run).with(hash_including(path: %r{search/issues}))

        expect { resolved_pr_numbers }.to raise_error(FastlaneCore::Interface::FastlaneError, /GitHub rate limit exceeded/)
      end
    end

    context 'when search returns empty and no fallback_commit_message is provided' do
      let(:empty_search_response) { { body: '{"items": []}' } }

      it 'returns empty without attempting fallback' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(empty_search_response)

        expect(Fastlane::Helper::GitHubHelper).not_to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{/pulls/\d+}))

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main'
        )

        expect(items).to eq([])
      end
    end

    context 'when search returns multiple PRs for the same SHA' do
      # GitHub's `SHA:<sha>` qualifier matches any PR whose branch contains the
      # commit, not just the PR that introduced it. When a stacked PR brings
      # the base branch into its head, the search returns spurious extra
      # candidates. Disambiguate by `merge_commit_sha` against the queried SHA.
      let(:multi_search_response) do
        {
          body: {
            'items' => [
              { 'number' => 6693, 'title' => 'Add workflowTrigger to ButtonComponent.Action' },
              { 'number' => 6697, 'title' => 'Cache decoded images by file URL in `FileImageLoader`' }
            ]
          }.to_json
        }
      end

      it 'returns the single PR whose merge_commit_sha matches the queried SHA' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(multi_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: '/repos/RevenueCat/mock-repo-name/pulls/6693'))
          .and_return({ body: { 'merge_commit_sha' => hash }.to_json })
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: '/repos/RevenueCat/mock-repo-name/pulls/6697'))
          .and_return({ body: { 'merge_commit_sha' => 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef' }.to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main'
        )

        expect(items.length).to eq(1)
        expect(items.first['number']).to eq(6693)
      end

      it 'returns the original list when no candidate matches by merge_commit_sha' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(multi_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{/pulls/\d+}))
          .and_return({ body: { 'merge_commit_sha' => 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef' }.to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main'
        )

        expect(items.length).to eq(2)
      end

      it 'returns the original list when more than one candidate matches by merge_commit_sha' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(multi_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{/pulls/\d+}))
          .and_return({ body: { 'merge_commit_sha' => hash }.to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main'
        )

        expect(items.length).to eq(2)
      end

      it 'treats failures while fetching candidate PR details as non-matches' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(multi_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: '/repos/RevenueCat/mock-repo-name/pulls/6693'))
          .and_return({ body: { 'merge_commit_sha' => hash }.to_json })
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: '/repos/RevenueCat/mock-repo-name/pulls/6697'))
          .and_raise(StandardError.new('502 Bad Gateway'))

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', 'main'
        )

        expect(items.length).to eq(1)
        expect(items.first['number']).to eq(6693)
      end

      it 'sleeps between candidate detail fetches when rate limit sleep is set' do
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{search/issues}))
          .and_return(multi_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: %r{/pulls/\d+}))
          .and_return({ body: { 'merge_commit_sha' => 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef' }.to_json })

        # Once before the commit-association lookup, once before the search and once
        # per candidate before its detail fetch (2 candidates).
        expect_any_instance_of(Object).to receive(:sleep).with(2).exactly(4).times

        Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 2, 'mock-repo-name', 'main'
        )
      end
    end

    context 'when base_branch is empty' do
      let(:multi_search_response) do
        {
          body: {
            'items' => [
              { 'number' => 6693, 'title' => 'Originating PR' },
              { 'number' => 6697, 'title' => 'Stacked PR that brought main commits into its head' }
            ]
          }.to_json
        }
      end

      it 'still searches and disambiguates without a base filter' do
        # When base_branch is empty (e.g. detached-HEAD CI on a tag), the search
        # collapses to the SHA filter alone. Disambiguation by merge_commit_sha
        # must still produce a single attribution.
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: "/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:+SHA:#{hash}"))
          .and_return(multi_search_response)
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: '/repos/RevenueCat/mock-repo-name/pulls/6693'))
          .and_return({ body: { 'merge_commit_sha' => hash }.to_json })
        allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(hash_including(path: '/repos/RevenueCat/mock-repo-name/pulls/6697'))
          .and_return({ body: { 'merge_commit_sha' => 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef' }.to_json })

        items = Fastlane::Helper::GitHubHelper.get_pr_resp_items_for_sha(
          hash, github_token, 0, 'mock-repo-name', ''
        )

        expect(items.length).to eq(1)
        expect(items.first['number']).to eq(6693)
      end
    end
  end

  describe '.mirrored_pr_reference' do
    let(:origin_sha) { '48d3b54ddb5fa14334adfbe2277b8a35ec3abbd6' }

    it 'reads the PR and the commit of the repo the commit was mirrored from' do
      message = "docs: rewrite the README (RevenueCat/cordova-plugin-purchases_internal#40)\n\nGitOrigin-RevId: #{origin_sha}\n"

      expect(described_class.mirrored_pr_reference(message)).to eq(
        repo_name: 'cordova-plugin-purchases_internal', pr_number: 40, origin_sha: origin_sha
      )
    end

    it 'is nil without a GitOrigin-RevId trailer' do
      expect(described_class.mirrored_pr_reference('docs: rewrite the README (RevenueCat/cordova-plugin-purchases_internal#40)')).to be_nil
    end

    it 'is nil without a PR of another repo in the subject' do
      expect(described_class.mirrored_pr_reference("docs: rewrite the README (#40)\n\nGitOrigin-RevId: #{origin_sha}")).to be_nil
    end
  end

  describe '.get_mirrored_pr_items' do
    let(:origin_sha) { '48d3b54ddb5fa14334adfbe2277b8a35ec3abbd6' }
    let(:mirrored_pr_reference) { { repo_name: 'cordova-plugin-purchases_internal', pr_number: 40, origin_sha: origin_sha } }

    def stub_internal_pr(merged_at, merge_commit_sha, base_ref)
      allow(described_class).to receive(:github_api_call_with_retry)
        .with(hash_including(path: '/repos/RevenueCat/cordova-plugin-purchases_internal/pulls/40'))
        .and_return(body: { 'number' => 40, 'merged_at' => merged_at, 'merge_commit_sha' => merge_commit_sha, 'base' => { 'ref' => base_ref } }.to_json)
    end

    it 'returns the PR of the repo the commit was mirrored from' do
      stub_internal_pr('2026-11-30T10:00:00Z', origin_sha, 'main')

      expect(described_class.get_mirrored_pr_items(mirrored_pr_reference, 'mock-github-token', 0).map { |pr| pr['number'] }).to eq([40])
    end

    it 'returns a PR from a stack, which targets the branch below it' do
      stub_internal_pr('2026-11-30T10:00:00Z', origin_sha, 'feature/stack-base')

      expect(described_class.get_mirrored_pr_items(mirrored_pr_reference, 'mock-github-token', 0).map { |pr| pr['number'] }).to eq([40])
    end

    it 'returns no PRs when that PR was not merged as the mirrored commit' do
      stub_internal_pr('2026-11-30T10:00:00Z', '0000000000000000000000000000000000000000', 'main')

      expect(described_class.get_mirrored_pr_items(mirrored_pr_reference, 'mock-github-token', 0)).to eq([])
    end

    it 'returns no PRs when that PR was not merged' do
      stub_internal_pr(nil, origin_sha, 'main')

      expect(described_class.get_mirrored_pr_items(mirrored_pr_reference, 'mock-github-token', 0)).to eq([])
    end

    it 'fails when that PR cannot be read' do
      allow(described_class).to receive(:github_api_call_with_retry)
        .and_raise(FastlaneCore::Interface::FastlaneError.new, 'GitHub responded with 404')

      expect { described_class.get_mirrored_pr_items(mirrored_pr_reference, 'mock-github-token', 0) }
        .to raise_error(FastlaneCore::Interface::FastlaneError, %r{Cannot read RevenueCat/cordova-plugin-purchases_internal#40.*GitHub responded with 404}m)
    end

    it 'returns no PRs without a GitHub token' do
      expect(described_class).not_to receive(:github_api_call_with_retry)

      expect(described_class.get_mirrored_pr_items(mirrored_pr_reference, '', 0)).to eq([])
    end
  end

  describe '.extract_pr_number_from_commit_message' do
    it 'extracts PR number from standard squash merge message' do
      result = Fastlane::Helper::GitHubHelper.send(
        :extract_pr_number_from_commit_message,
        "Add some feature (#1234)\n\n* commit 1\n* commit 2"
      )
      expect(result).to eq(1234)
    end

    it 'extracts last PR number from external contributor message' do
      result = Fastlane::Helper::GitHubHelper.send(
        :extract_pr_number_from_commit_message,
        "[EXTERNAL] fix: guard something (#3367) by @matteinn (#3368)"
      )
      expect(result).to eq(3368)
    end

    it 'returns nil when no PR number present' do
      result = Fastlane::Helper::GitHubHelper.send(
        :extract_pr_number_from_commit_message,
        "Some commit without PR reference"
      )
      expect(result).to be_nil
    end

    it 'only considers the first line' do
      result = Fastlane::Helper::GitHubHelper.send(
        :extract_pr_number_from_commit_message,
        "Main title (#100)\n\nBody mentions (#999)"
      )
      expect(result).to eq(100)
    end

    it 'returns nil for nil input' do
      result = Fastlane::Helper::GitHubHelper.send(:extract_pr_number_from_commit_message, nil)
      expect(result).to be_nil
    end
  end

  describe '.get_commits_since_old_version' do
    let(:server_url) { 'https://api.github.com' }
    let(:http_method) { 'GET' }
    let(:last_commit_sha) { 'cfdd80f73d8c91121313d72227b4cbe283b57c1e' }
    let(:github_token) { 'mock-github-token' }
    let(:get_commits_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release.json") }
    end

    it 'returns commits from response' do
      allow(Fastlane::Actions::LastGitCommitAction).to receive(:run)
        .and_return(commit_hash: last_commit_sha)
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(server_url: server_url,
              path: "/repos/RevenueCat/mock-repo-name/compare/1.11.0...#{last_commit_sha}",
              http_method: http_method,
              body: {},
              api_token: github_token)
        .and_return(get_commits_response)

      items = Fastlane::Helper::GitHubHelper.get_commits_since_old_version(github_token, '1.11.0', 'mock-repo-name')

      github_response = get_commits_response
      body = JSON.parse(github_response[:body])
      expected_items = body["commits"]

      expect(items).not_to be_nil
      expect(items.length).to eq(5)
      expected_items.each do |item|
        expect(expected_items.include?(item)).to be_truthy
      end
    end
  end

  describe '.get_releases_between_tags' do
    let(:server_url) { 'https://api.github.com' }
    let(:http_method) { 'GET' }
    let(:github_token) { 'mock-github-token' }
    let(:repo_name) { 'mock-repo-name' }

    def stub_releases_api_with(releases)
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(
                server_url: server_url,
                http_method: http_method,
                path: "repos/RevenueCat/#{repo_name}/releases?per_page=50",
                api_token: github_token
              ))
        .and_return(body: releases.to_json)
    end

    it 'returns published non-prerelease releases strictly above start_tag and at-or-below end_tag' do
      stub_releases_api_with([
                               { 'tag_name' => '1.38.0', 'draft' => false, 'prerelease' => false },
                               { 'tag_name' => '1.37.0', 'draft' => false, 'prerelease' => false },
                               { 'tag_name' => '1.36.0', 'draft' => false, 'prerelease' => false },
                               { 'tag_name' => '1.35.0', 'draft' => false, 'prerelease' => false },
                               { 'tag_name' => '1.34.0', 'draft' => false, 'prerelease' => false },
                               { 'tag_name' => '1.39.0', 'draft' => false, 'prerelease' => false }
                             ])

      releases = Fastlane::Helper::GitHubHelper.get_releases_between_tags(
        github_token, '1.34.0', '1.38.0', repo_name
      )

      expect(releases.map { |r| r['tag_name'] }).to eq(['1.38.0', '1.37.0', '1.36.0', '1.35.0'])
    end

    it 'excludes prereleases' do
      stub_releases_api_with([
                               { 'tag_name' => '1.38.0', 'draft' => false, 'prerelease' => false },
                               { 'tag_name' => '1.38.0-rc.1', 'draft' => false, 'prerelease' => true },
                               { 'tag_name' => '1.37.0', 'draft' => false, 'prerelease' => false }
                             ])

      releases = Fastlane::Helper::GitHubHelper.get_releases_between_tags(
        github_token, '1.36.0', '1.38.0', repo_name
      )

      expect(releases.map { |r| r['tag_name'] }).to eq(['1.38.0', '1.37.0'])
    end

    it 'excludes draft releases (which may carry placeholder tag_name values)' do
      stub_releases_api_with([
                               { 'tag_name' => '1.38.0', 'draft' => false, 'prerelease' => false },
                               { 'tag_name' => '1.37.0', 'draft' => false, 'prerelease' => false },
                               { 'tag_name' => 'v0.0.1', 'draft' => true,  'prerelease' => true }
                             ])

      releases = Fastlane::Helper::GitHubHelper.get_releases_between_tags(
        github_token, '1.36.0', '1.38.0', repo_name
      )

      expect(releases.map { |r| r['tag_name'] }).to eq(['1.38.0', '1.37.0'])
    end
  end

  describe '.create_github_release' do
    let(:server_url) { 'https://api.github.com' }
    let(:repo_name) { 'mock-repo-name' }
    let(:http_method) { 'POST' }
    let(:github_token) { 'mock-github-token' }
    let(:release_version) { '1.11.0' }
    let(:release_description) { 'Release description' }
    let(:commit_hash) { 'commit-hash' }
    let(:is_prerelease) { false }
    let(:is_latest_stable_release) { 'true' }
    let(:create_release_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/create_release_response.json") }
    end

    it 'creates a release' do
      expected_params = {
        server_url: server_url,
        path: "repos/RevenueCat/#{repo_name}/releases",
        http_method: http_method,
        body: {
          'tag_name' => release_version,
          'draft' => false,
          'prerelease' => is_prerelease,
          'generate_release_notes' => true,
          'make_latest' => is_latest_stable_release,
          'name' => release_version,
          'body' => release_description,
          'target_commitish' => commit_hash
        },
        api_token: github_token
      }

      allow(Fastlane::Helper::GitHubHelper).to receive(:tag_exists?)
        .with("RevenueCat/#{repo_name}", release_version, github_token, server_url)
        .and_return(false)
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(expected_params))
        .and_return(create_release_response)

      Fastlane::Helper::GitHubHelper.create_github_release(release_params)

      github_response = create_release_response
      body = JSON.parse(github_response[:body])

      expect(body).not_to be_nil
    end

    let(:release_params) do
      {
        repository_name: "RevenueCat/#{repo_name}",
        api_token: github_token,
        name: release_version,
        tag_name: release_version,
        description: release_description,
        commitish: commit_hash,
        is_draft: false,
        is_prerelease: is_prerelease,
        make_latest: is_latest_stable_release,
        is_generate_release_notes: true,
        server_url: server_url
      }
    end

    it 'releases an existing tag without the commitish, which the repository may not have' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:tag_exists?)
        .with("RevenueCat/#{repo_name}", release_version, github_token, server_url)
        .and_return(true)
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'POST', body: hash_excluding('target_commitish')))
        .and_return(create_release_response)

      Fastlane::Helper::GitHubHelper.create_github_release(release_params)
    end

    it 'returns nil when the release already exists' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:tag_exists?).and_return(true)
      already_exists = { status: 422, body: '{"message":"Validation Failed","errors":[{"resource":"Release","code":"already_exists","field":"tag_name"}]}' }
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry) do |params|
        params[:error_handlers][422].call(already_exists)
      end

      expect(Fastlane::Helper::GitHubHelper.create_github_release(release_params)).to be_nil
    end

    it 'fails when GitHub rejects the release for another reason' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:tag_exists?).and_return(false)
      invalid_commitish = { status: 422, body: '{"message":"Validation Failed","errors":[{"resource":"Release","code":"invalid","field":"target_commitish"}]}' }
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry) do |params|
        params[:error_handlers][422].call(invalid_commitish)
      end

      expect do
        Fastlane::Helper::GitHubHelper.create_github_release(release_params)
      end.to raise_error(FastlaneCore::Interface::FastlaneError, "GitHub could not create the release on tag #{release_version}")
    end

    let(:release_with_assets_params) do
      {
        repository_name: "RevenueCat/#{repo_name}",
        api_token: github_token,
        name: release_version,
        tag_name: release_version,
        upload_assets: ['asset.zip'],
        make_latest: is_latest_stable_release,
        server_url: server_url
      }
    end

    it 'uploads assets to a draft and publishes it afterwards' do
      release_url, upload_url = JSON.parse(create_release_response[:body]).values_at('url', 'upload_url')

      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'POST',
                             path: "repos/RevenueCat/#{repo_name}/releases",
                             body: hash_including('draft' => true)))
        .ordered
        .and_return(create_release_response)
      expect(Fastlane::Helper::GitHubHelper).to receive(:upload_assets)
        .with(['asset.zip'], upload_url, github_token)
        .ordered
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'PATCH',
                             url: release_url,
                             body: { 'draft' => false, 'make_latest' => is_latest_stable_release }))
        .ordered
        .and_return(create_release_response)

      Fastlane::Helper::GitHubHelper.create_github_release(release_with_assets_params)
    end

    it 'keeps a requested draft unpublished after uploading assets' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'POST', body: hash_including('draft' => true)))
        .and_return(create_release_response)
      expect(Fastlane::Helper::GitHubHelper).to receive(:upload_assets)

      Fastlane::Helper::GitHubHelper.create_github_release(release_with_assets_params.merge(is_draft: true))
    end
  end

  describe '.tag_exists?' do
    let(:server_url) { 'https://api.github.com' }

    it 'is true when GitHub has the tag' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'GET', path: 'repos/RevenueCat/mock-repo/git/ref/tags/1.11.0'))
        .and_return({ status: 200, body: '{}' })

      expect(Fastlane::Helper::GitHubHelper.tag_exists?('RevenueCat/mock-repo', '1.11.0', 'mock-token', server_url)).to be(true)
    end

    it 'is false when GitHub answers 404' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry) do |params|
        params[:error_handlers][404].call({ status: 404 })
        { status: 404, body: '{"message":"Not Found"}' }
      end

      expect(Fastlane::Helper::GitHubHelper.tag_exists?('RevenueCat/mock-repo', '1.11.0', 'mock-token', server_url)).to be(false)
    end
  end

  describe '.pr_approved_by_org_member_with_write_permissions?' do
    let(:github_token) { 'mock-github-token' }
    let(:pr_url) { 'https://github.com/RevenueCat/purchases-ios/pull/42' }

    it 'returns true when an approved reviewer has write permission' do
      reviews = [
        { 'user' => { 'login' => 'dev1' }, 'state' => 'APPROVED' }
      ]
      permission_resp = { 'permission' => 'write' }

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_collaborator_permission)
        .with('RevenueCat', 'purchases-ios', 'dev1', github_token)
        .and_return(permission_resp)

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be true
    end

    it 'returns true when an approved reviewer has admin permission' do
      reviews = [
        { 'user' => { 'login' => 'admin1' }, 'state' => 'APPROVED' }
      ]
      permission_resp = { 'permission' => 'admin' }

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_collaborator_permission)
        .with('RevenueCat', 'purchases-ios', 'admin1', github_token)
        .and_return(permission_resp)

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be true
    end

    it 'returns false when the only approved reviewer has read permission' do
      reviews = [
        { 'user' => { 'login' => 'reader1' }, 'state' => 'APPROVED' }
      ]
      permission_resp = { 'permission' => 'read' }

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_collaborator_permission)
        .with('RevenueCat', 'purchases-ios', 'reader1', github_token)
        .and_return(permission_resp)

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be false
    end

    it 'returns false when there are no reviews' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return([])

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be false
    end

    it 'returns false when all reviews are CHANGES_REQUESTED' do
      reviews = [
        { 'user' => { 'login' => 'dev1' }, 'state' => 'CHANGES_REQUESTED' }
      ]

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be false
    end

    it 'uses latest decisive review state per user (approval overridden by changes requested)' do
      reviews = [
        { 'user' => { 'login' => 'dev1' }, 'state' => 'APPROVED' },
        { 'user' => { 'login' => 'dev1' }, 'state' => 'CHANGES_REQUESTED' }
      ]

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be false
    end

    it 'ignores COMMENTED reviews when determining latest state' do
      reviews = [
        { 'user' => { 'login' => 'dev1' }, 'state' => 'APPROVED' },
        { 'user' => { 'login' => 'dev1' }, 'state' => 'COMMENTED' }
      ]
      permission_resp = { 'permission' => 'write' }

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_collaborator_permission)
        .with('RevenueCat', 'purchases-ios', 'dev1', github_token)
        .and_return(permission_resp)

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be true
    end

    it 'returns true when at least one of multiple reviewers is an approved writer' do
      reviews = [
        { 'user' => { 'login' => 'reader1' }, 'state' => 'APPROVED' },
        { 'user' => { 'login' => 'writer1' }, 'state' => 'APPROVED' }
      ]

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_collaborator_permission)
        .with('RevenueCat', 'purchases-ios', 'reader1', github_token)
        .and_return({ 'permission' => 'read' })
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_collaborator_permission)
        .with('RevenueCat', 'purchases-ios', 'writer1', github_token)
        .and_return({ 'permission' => 'write' })

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be true
    end

    it 'returns false when approval is dismissed' do
      reviews = [
        { 'user' => { 'login' => 'dev1' }, 'state' => 'APPROVED' },
        { 'user' => { 'login' => 'dev1' }, 'state' => 'DISMISSED' }
      ]

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be false
    end

    it 'returns true when re-approved after changes requested' do
      reviews = [
        { 'user' => { 'login' => 'dev1' }, 'state' => 'CHANGES_REQUESTED' },
        { 'user' => { 'login' => 'dev1' }, 'state' => 'APPROVED' }
      ]
      permission_resp = { 'permission' => 'write' }

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_collaborator_permission)
        .with('RevenueCat', 'purchases-ios', 'dev1', github_token)
        .and_return(permission_resp)

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be true
    end

    it 'returns false gracefully when collaborator permission check fails (e.g. non-collaborator 404)' do
      reviews = [
        { 'user' => { 'login' => 'outsider1' }, 'state' => 'APPROVED' }
      ]

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(path: "/repos/RevenueCat/purchases-ios/collaborators/outsider1/permission"))
        .and_raise(StandardError.new("404 Not Found"))

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be false
    end

    it 'returns true when an approved reviewer has maintain permission' do
      reviews = [
        { 'user' => { 'login' => 'maintainer1' }, 'state' => 'APPROVED' }
      ]
      permission_resp = { 'permission' => 'maintain' }

      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_reviews)
        .with('RevenueCat', 'purchases-ios', '42', github_token)
        .and_return(reviews)
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_collaborator_permission)
        .with('RevenueCat', 'purchases-ios', 'maintainer1', github_token)
        .and_return(permission_resp)

      result = Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?(pr_url, github_token)
      expect(result).to be true
    end

    it 'raises an error for an invalid PR URL' do
      expect do
        Fastlane::Helper::GitHubHelper.pr_approved_by_org_member_with_write_permissions?('not-a-url', github_token)
      end.to raise_error(FastlaneCore::Interface::FastlaneError, /Could not parse PR URL/)
    end
  end

  describe '.github_api_call_with_retry' do
    let(:api_params) do
      {
        server_url: 'https://api.github.com',
        path: '/test/path',
        http_method: 'GET',
        body: {},
        api_token: 'test-token'
      }
    end
    let(:successful_response) { { body: '{"success": true}' } }

    context 'when API call succeeds on first try' do
      it 'returns the response without retries' do
        expect(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(api_params))
          .once
          .and_return(successful_response)

        result = Fastlane::Helper::GitHubHelper.github_api_call_with_retry(**api_params)
        expect(result).to eq(successful_response)
      end
    end

    context 'when API call hits rate limit but succeeds on retry' do
      it 'retries and succeeds on second attempt' do
        rate_limit_error = StandardError.new('GitHub responded with 403 rate limit exceeded')

        expect(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(api_params))
          .once
          .and_raise(rate_limit_error)

        expect(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(api_params))
          .once
          .and_return(successful_response)

        allow_any_instance_of(Object).to receive(:sleep)

        result = Fastlane::Helper::GitHubHelper.github_api_call_with_retry(**api_params)
        expect(result).to eq(successful_response)
      end
    end

    context 'when API call exhausts all retries' do
      it 'raises user error after max retries' do
        rate_limit_error = StandardError.new('GitHub responded with 403 rate limit exceeded')

        expect(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(api_params))
          .exactly(4).times # Initial call + 3 retries
          .and_raise(rate_limit_error)

        # Allow sleep to be called (we just care that retries happen and final error is raised)
        allow_any_instance_of(Object).to receive(:sleep)

        expect do
          Fastlane::Helper::GitHubHelper.github_api_call_with_retry(**api_params)
        end.to raise_error(FastlaneCore::Interface::FastlaneError, /GitHub rate limit exceeded and max retries \(3\) reached/)
      end
    end

    context 'when API call fails with non-rate-limit error' do
      it 'raises the error immediately without retries' do
        non_rate_limit_error = StandardError.new('Some other error')

        expect(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(api_params))
          .once
          .and_raise(non_rate_limit_error)

        expect_any_instance_of(Object).not_to receive(:sleep)

        expect do
          Fastlane::Helper::GitHubHelper.github_api_call_with_retry(**api_params)
        end.to raise_error(non_rate_limit_error)
      end
    end

    context 'when API call fails with 403 but not rate limit related' do
      it 'raises the error immediately without retries' do
        auth_error = StandardError.new('GitHub responded with 403 forbidden access')

        expect(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(api_params))
          .once
          .and_raise(auth_error)

        expect_any_instance_of(Object).not_to receive(:sleep)

        expect do
          Fastlane::Helper::GitHubHelper.github_api_call_with_retry(**api_params)
        end.to raise_error(auth_error)
      end
    end

    context 'with custom max_retries' do
      it 'respects the custom retry limit' do
        rate_limit_error = StandardError.new('GitHub responded with 403 rate limit exceeded')

        expect(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(api_params))
          .exactly(2).times # Initial call + 1 retry
          .and_raise(rate_limit_error)

        allow_any_instance_of(Object).to receive(:sleep)

        expect do
          Fastlane::Helper::GitHubHelper.github_api_call_with_retry(max_retries: 1, **api_params)
        end.to raise_error(FastlaneCore::Interface::FastlaneError, /GitHub rate limit exceeded and max retries \(1\) reached/)
      end
    end

    context 'when GitHub responds with an error' do
      let(:logged) { [] }

      def stub_github_response(status, body)
        response = double('response', body: body)
        allow(response).to receive(:[]).with(:status).and_return(status)
        allow(Fastlane::Actions::GithubApiAction).to receive(:call_endpoint).and_return(response)
      end

      before do
        %i[error important message verbose].each do |level|
          allow(Fastlane::UI).to receive(level) { |msg| logged << msg.to_s }
        end
      end

      it 'does not log the request headers or the token' do
        stub_github_response(404, '{"message": "Not Found"}')

        expect do
          Fastlane::Helper::GitHubHelper.github_api_call_with_retry(**api_params)
        end.to raise_error(FastlaneCore::Interface::FastlaneError, /GitHub responded with 404/)

        expect(logged.join("\n")).not_to include('Authorization')
        expect(logged.join("\n")).not_to include(Base64.strict_encode64('test-token'))
        expect(logged.join("\n")).to include('GET https://api.github.com/test/path')
      end

      it 'still retries on rate limit without logging the token' do
        stub_github_response(403, '{"message": "API rate limit exceeded for user ID 1."}')
        allow(Fastlane::Helper::GitHubHelper).to receive(:sleep)

        expect do
          Fastlane::Helper::GitHubHelper.github_api_call_with_retry(max_retries: 1, **api_params)
        end.to raise_error(FastlaneCore::Interface::FastlaneError, /max retries \(1\) reached/)

        expect(Fastlane::Actions::GithubApiAction).to have_received(:call_endpoint).twice
        expect(logged.join("\n")).not_to include('Authorization')
      end

      it 'prefers the caller-provided handler for that status' do
        stub_github_response(422, '{}')

        result = Fastlane::Helper::GitHubHelper.github_api_call_with_retry(error_handlers: { 422 => proc {} }, **api_params)

        expect(result[:status]).to eq(422)
      end
    end
  end

  describe '.find_unique_open_pr_number' do
    let(:repo_name) { 'RevenueCat/mock-repo-name' }
    let(:api_token) { 'mock-github-token' }
    let(:branch) { 'release/5.60.0' }
    let(:base_branch) { 'main' }

    def expected_path_with_base(head_branch, target_base)
      query = URI.encode_www_form(head: "RevenueCat:#{head_branch}", state: "open", base: target_base)
      "/repos/#{repo_name}/pulls?#{query}"
    end

    def expected_path_without_base(head_branch)
      query = URI.encode_www_form(head: "RevenueCat:#{head_branch}", state: "open")
      "/repos/#{repo_name}/pulls?#{query}"
    end

    context 'with base_branch specified' do
      it 'returns the PR number for a single matching PR' do
        pr_response = { body: [{ "number" => 42, "title" => "Release PR" }].to_json }

        expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(
            server_url: 'https://api.github.com',
            http_method: 'GET',
            path: expected_path_with_base(branch, base_branch),
            api_token: api_token
          )
          .and_return(pr_response)

        result = Fastlane::Helper::GitHubHelper.find_unique_open_pr_number(
          repo_name: repo_name,
          branch: branch,
          base_branch: base_branch,
          api_token: api_token
        )

        expect(result).to eq(42)
      end

      it 'raises error when no open PR is found' do
        empty_response = { body: [].to_json }

        expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .and_return(empty_response)

        expect do
          Fastlane::Helper::GitHubHelper.find_unique_open_pr_number(
            repo_name: repo_name,
            branch: branch,
            base_branch: base_branch,
            api_token: api_token
          )
        end.to raise_error(FastlaneCore::Interface::FastlaneError, /No open PR found from #{Regexp.escape(branch)} into #{base_branch}/)
      end

      it 'picks the first (most recent) PR and warns when multiple match' do
        newer_pr = { "number" => 42, "title" => "New PR" }
        older_pr = { "number" => 10, "title" => "Old PR" }
        multi_response = { body: [newer_pr, older_pr].to_json }

        expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .and_return(multi_response)

        expect(FastlaneCore::UI).to receive(:important)
          .with("Found 2 open PRs from #{branch} into #{base_branch}, using the most recent one")

        result = Fastlane::Helper::GitHubHelper.find_unique_open_pr_number(
          repo_name: repo_name,
          branch: branch,
          base_branch: base_branch,
          api_token: api_token
        )

        expect(result).to eq(42)
      end

      it 'URL-encodes branch names with special characters' do
        special_branch = 'feature/foo&bar#1'
        pr_response = { body: [{ "number" => 7, "title" => "Special" }].to_json }

        expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(
            server_url: 'https://api.github.com',
            http_method: 'GET',
            path: expected_path_with_base(special_branch, base_branch),
            api_token: api_token
          )
          .and_return(pr_response)

        result = Fastlane::Helper::GitHubHelper.find_unique_open_pr_number(
          repo_name: repo_name,
          branch: special_branch,
          base_branch: base_branch,
          api_token: api_token
        )

        expect(result).to eq(7)
      end
    end

    context 'without base_branch' do
      it 'returns the PR number when exactly one open PR exists' do
        pr_response = { body: [{ "number" => 99, "title" => "Release PR" }].to_json }

        expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .with(
            server_url: 'https://api.github.com',
            http_method: 'GET',
            path: expected_path_without_base(branch),
            api_token: api_token
          )
          .and_return(pr_response)

        result = Fastlane::Helper::GitHubHelper.find_unique_open_pr_number(
          repo_name: repo_name,
          branch: branch,
          api_token: api_token
        )

        expect(result).to eq(99)
      end

      it 'raises error when no open PR is found' do
        empty_response = { body: [].to_json }

        expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .and_return(empty_response)

        expect do
          Fastlane::Helper::GitHubHelper.find_unique_open_pr_number(
            repo_name: repo_name,
            branch: branch,
            api_token: api_token
          )
        end.to raise_error(FastlaneCore::Interface::FastlaneError, /No open PR found from #{Regexp.escape(branch)}/)
      end

      it 'raises error when multiple open PRs exist' do
        pr1 = { "number" => 42, "title" => "PR to main", "base" => { "ref" => "main" } }
        pr2 = { "number" => 10, "title" => "PR to develop", "base" => { "ref" => "develop" } }
        multi_response = { body: [pr1, pr2].to_json }

        expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
          .and_return(multi_response)

        expect do
          Fastlane::Helper::GitHubHelper.find_unique_open_pr_number(
            repo_name: repo_name,
            branch: branch,
            api_token: api_token
          )
        end.to raise_error(FastlaneCore::Interface::FastlaneError, /Found 2 open PRs.*Specify base_branch to disambiguate/)
      end
    end

    it 'propagates network errors' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .and_raise(StandardError.new("Connection refused"))

      expect do
        Fastlane::Helper::GitHubHelper.find_unique_open_pr_number(
          repo_name: repo_name,
          branch: branch,
          base_branch: base_branch,
          api_token: api_token
        )
      end.to raise_error(StandardError, /Connection refused/)
    end
  end

  describe '.enable_auto_merge' do
    let(:repo_name) { 'RevenueCat/mock-repo-name' }
    let(:pr_number) { 42 }
    let(:api_token) { 'mock-github-token' }
    let(:node_id) { 'PR_kwDOFake123' }

    it 'enables auto-merge with SQUASH merge method' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'GET',
          path: "/repos/#{repo_name}/pulls/#{pr_number}",
          api_token: api_token
        )
        .and_return({ json: { 'node_id' => node_id } })

      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'POST',
          path: '/graphql',
          body: { query: "mutation { enablePullRequestAutoMerge(input: {pullRequestId: \"#{node_id}\", mergeMethod: SQUASH}) { pullRequest { autoMergeRequest { enabledAt } } } }" },
          api_token: api_token
        )
        .and_return({ json: {} })

      Fastlane::Helper::GitHubHelper.enable_auto_merge(
        repo_name: repo_name,
        pr_number: pr_number,
        api_token: api_token
      )
    end

    it 'supports custom merge method' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'GET',
          path: "/repos/#{repo_name}/pulls/#{pr_number}",
          api_token: api_token
        )
        .and_return({ json: { 'node_id' => node_id } })

      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'POST',
          path: '/graphql',
          body: { query: "mutation { enablePullRequestAutoMerge(input: {pullRequestId: \"#{node_id}\", mergeMethod: MERGE}) { pullRequest { autoMergeRequest { enabledAt } } } }" },
          api_token: api_token
        )
        .and_return({ json: {} })

      Fastlane::Helper::GitHubHelper.enable_auto_merge(
        repo_name: repo_name,
        pr_number: pr_number,
        api_token: api_token,
        merge_method: 'MERGE'
      )
    end

    it 'raises error if node_id is nil' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'GET',
          path: "/repos/#{repo_name}/pulls/#{pr_number}",
          api_token: api_token
        )
        .and_return({ json: { 'node_id' => nil } })

      expect(Fastlane::Helper::GitHubHelper).not_to receive(:github_api_call_with_retry)
        .with(hash_including(path: '/graphql'))

      expect do
        Fastlane::Helper::GitHubHelper.enable_auto_merge(
          repo_name: repo_name,
          pr_number: pr_number,
          api_token: api_token
        )
      end.to raise_error(FastlaneCore::Interface::FastlaneError, /Could not retrieve node_id for PR ##{pr_number}/)
    end

    it 'raises error if GraphQL response contains errors' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'GET',
          path: "/repos/#{repo_name}/pulls/#{pr_number}",
          api_token: api_token
        )
        .and_return({ json: { 'node_id' => node_id } })

      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'POST',
          path: '/graphql',
          body: { query: "mutation { enablePullRequestAutoMerge(input: {pullRequestId: \"#{node_id}\", mergeMethod: SQUASH}) { pullRequest { autoMergeRequest { enabledAt } } } }" },
          api_token: api_token
        )
        .and_return({ json: { 'errors' => [{ 'message' => 'Pull request Auto merge is not allowed for this repository' }] } })

      expect do
        Fastlane::Helper::GitHubHelper.enable_auto_merge(
          repo_name: repo_name,
          pr_number: pr_number,
          api_token: api_token
        )
      end.to raise_error(FastlaneCore::Interface::FastlaneError, /Failed to enable auto-merge for PR ##{pr_number}/)
    end

    it 'retries on unstable status error and succeeds' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'GET', path: "/repos/#{repo_name}/pulls/#{pr_number}"))
        .and_return({ json: { 'node_id' => node_id } })

      unstable_response = { json: { 'errors' => [{ 'message' => 'Pull request is in unstable status' }] } }
      success_response = { json: {} }

      call_count = 0
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'POST', path: '/graphql')) do
          call_count += 1
          call_count <= 2 ? unstable_response : success_response
        end

      allow_any_instance_of(Object).to receive(:sleep)

      Fastlane::Helper::GitHubHelper.enable_auto_merge(
        repo_name: repo_name,
        pr_number: pr_number,
        api_token: api_token,
        initial_wait: 1
      )

      expect(call_count).to eq(3)
    end

    it 'raises error after exhausting retries on unstable status' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'GET', path: "/repos/#{repo_name}/pulls/#{pr_number}"))
        .and_return({ json: { 'node_id' => node_id } })

      unstable_response = { json: { 'errors' => [{ 'message' => 'Pull request is in unstable status' }] } }
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'POST', path: '/graphql'))
        .and_return(unstable_response)

      allow_any_instance_of(Object).to receive(:sleep)

      expect do
        Fastlane::Helper::GitHubHelper.enable_auto_merge(
          repo_name: repo_name,
          pr_number: pr_number,
          api_token: api_token,
          max_retries: 2,
          initial_wait: 1
        )
      end.to raise_error(FastlaneCore::Interface::FastlaneError, /Failed to enable auto-merge for PR ##{pr_number}/)
    end

    it 'does not retry on non-unstable GraphQL errors' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'GET', path: "/repos/#{repo_name}/pulls/#{pr_number}"))
        .and_return({ json: { 'node_id' => node_id } })

      error_response = { json: { 'errors' => [{ 'message' => 'Pull request Auto merge is not allowed for this repository' }] } }
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'POST', path: '/graphql'))
        .once
        .and_return(error_response)

      expect_any_instance_of(Object).not_to receive(:sleep)

      expect do
        Fastlane::Helper::GitHubHelper.enable_auto_merge(
          repo_name: repo_name,
          pr_number: pr_number,
          api_token: api_token,
          max_retries: 3,
          initial_wait: 1
        )
      end.to raise_error(FastlaneCore::Interface::FastlaneError, /Failed to enable auto-merge for PR ##{pr_number}/)
    end

    it 'uses exponential backoff for wait times' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'GET', path: "/repos/#{repo_name}/pulls/#{pr_number}"))
        .and_return({ json: { 'node_id' => node_id } })

      unstable_response = { json: { 'errors' => [{ 'message' => 'Pull request is in unstable status' }] } }
      call_count = 0
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'POST', path: '/graphql')) do
          call_count += 1
          call_count <= 3 ? unstable_response : { json: {} }
        end

      sleep_times = []
      allow(Fastlane::Helper::GitHubHelper).to receive(:sleep) { |seconds| sleep_times << seconds }

      Fastlane::Helper::GitHubHelper.enable_auto_merge(
        repo_name: repo_name,
        pr_number: pr_number,
        api_token: api_token,
        initial_wait: 10
      )

      expect(sleep_times).to eq([10, 20, 40])
    end
  end

  describe '.merge_queue_enabled?' do
    let(:repo_name) { 'RevenueCat/mock-repo-name' }
    let(:pr_number) { 42 }
    let(:api_token) { 'mock-github-token' }

    def stub_merge_queue_query(json)
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'POST',
          path: '/graphql',
          body: { query: 'query { repository(owner: "RevenueCat", name: "mock-repo-name") { pullRequest(number: 42) { mergeQueue { id } } } }' },
          api_token: api_token
        )
        .and_return({ json: json })
    end

    it 'returns true when the base branch has a merge queue' do
      stub_merge_queue_query({ 'data' => { 'repository' => { 'pullRequest' => { 'mergeQueue' => { 'id' => 'MQ_fake' } } } } })

      expect(
        Fastlane::Helper::GitHubHelper.merge_queue_enabled?(repo_name: repo_name, pr_number: pr_number, api_token: api_token)
      ).to be true
    end

    it 'returns false when the base branch has no merge queue' do
      stub_merge_queue_query({ 'data' => { 'repository' => { 'pullRequest' => { 'mergeQueue' => nil } } } })

      expect(
        Fastlane::Helper::GitHubHelper.merge_queue_enabled?(repo_name: repo_name, pr_number: pr_number, api_token: api_token)
      ).to be false
    end

    it 'raises error if GraphQL response contains errors' do
      stub_merge_queue_query({ 'errors' => [{ 'message' => 'Could not resolve to a PullRequest' }] })

      expect do
        Fastlane::Helper::GitHubHelper.merge_queue_enabled?(repo_name: repo_name, pr_number: pr_number, api_token: api_token)
      end.to raise_error(FastlaneCore::Interface::FastlaneError, /Failed to check the merge queue for PR #42: Could not resolve to a PullRequest/)
    end
  end

  describe '.enqueue_pr' do
    let(:repo_name) { 'RevenueCat/mock-repo-name' }
    let(:pr_number) { 42 }
    let(:api_token) { 'mock-github-token' }
    let(:node_id) { 'PR_kwDOFake123' }

    it 'enqueues PR into merge queue' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'GET',
          path: "/repos/#{repo_name}/pulls/#{pr_number}",
          api_token: api_token
        )
        .and_return({ json: { 'node_id' => node_id } })

      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'POST',
          path: '/graphql',
          body: { query: "mutation { enqueuePullRequest(input: {pullRequestId: \"#{node_id}\"}) { mergeQueueEntry { id } } }" },
          api_token: api_token
        )
        .and_return({ json: {} })

      Fastlane::Helper::GitHubHelper.enqueue_pr(
        repo_name: repo_name,
        pr_number: pr_number,
        api_token: api_token
      )
    end

    it 'raises error if node_id is nil' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(
          server_url: 'https://api.github.com',
          http_method: 'GET',
          path: "/repos/#{repo_name}/pulls/#{pr_number}",
          api_token: api_token
        )
        .and_return({ json: { 'node_id' => nil } })

      expect(Fastlane::Helper::GitHubHelper).not_to receive(:github_api_call_with_retry)
        .with(hash_including(path: '/graphql'))

      expect do
        Fastlane::Helper::GitHubHelper.enqueue_pr(
          repo_name: repo_name,
          pr_number: pr_number,
          api_token: api_token
        )
      end.to raise_error(FastlaneCore::Interface::FastlaneError, /Could not retrieve node_id for PR ##{pr_number}/)
    end

    it 'raises error if GraphQL response contains errors' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'GET', path: "/repos/#{repo_name}/pulls/#{pr_number}"))
        .and_return({ json: { 'node_id' => node_id } })

      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(http_method: 'POST', path: '/graphql'))
        .and_return({ json: { 'errors' => [{ 'message' => 'Merge queue is not enabled for this branch' }] } })

      expect do
        Fastlane::Helper::GitHubHelper.enqueue_pr(
          repo_name: repo_name,
          pr_number: pr_number,
          api_token: api_token
        )
      end.to raise_error(FastlaneCore::Interface::FastlaneError, /Failed to enqueue PR ##{pr_number}/)
    end

    it 'propagates network errors' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .and_raise(StandardError.new("Connection refused"))

      expect do
        Fastlane::Helper::GitHubHelper.enqueue_pr(
          repo_name: repo_name,
          pr_number: pr_number,
          api_token: api_token
        )
      end.to raise_error(StandardError, /Connection refused/)
    end
  end

  describe '.merge_pr' do
    let(:repo_name) { 'RevenueCat/mock-repo-name' }
    let(:pr_number) { 42 }
    let(:api_token) { 'mock-github-token' }
    let(:captured_handlers) { {} }

    before do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry) do |**kwargs|
        captured_handlers.merge!(kwargs[:error_handlers] || {})
        { status: 200, body: '{"merged": true}' }
      end
    end

    def call_merge_pr(**overrides)
      Fastlane::Helper::GitHubHelper.merge_pr(
        repo_name: repo_name,
        pr_number: pr_number,
        api_token: api_token,
        **overrides
      )
    end

    it 'merges the PR with squash by default' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(
                http_method: 'PUT',
                path: "/repos/#{repo_name}/pulls/#{pr_number}/merge",
                body: { merge_method: 'squash' }
              ))

      call_merge_pr
    end

    it 'downcases the merge method for the REST API' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(body: { merge_method: 'rebase' }))

      call_merge_pr(merge_method: 'REBASE')
    end

    it 'error handler for 405 raises with conflict message' do
      call_merge_pr

      expect { captured_handlers[405].call(body: 'conflict details') }
        .to raise_error(FastlaneCore::Interface::FastlaneError, /not mergeable.*conflict details/)
    end

    it 'error handler for 409 raises with checks-not-passed message' do
      call_merge_pr

      expect { captured_handlers[409].call(body: 'checks pending') }
        .to raise_error(FastlaneCore::Interface::FastlaneError, /could not be merged.*checks pending/)
    end

    it 'error handler for unexpected status raises with status and body' do
      call_merge_pr

      expect { captured_handlers['*'].call(status: 500, body: 'Internal Server Error') }
        .to raise_error(FastlaneCore::Interface::FastlaneError, /500.*Internal Server Error/)
    end

    it 'propagates network errors' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .and_raise(StandardError.new("Connection refused"))

      expect { call_merge_pr }.to raise_error(StandardError, /Connection refused/)
    end
  end

  describe '.update_pr_branch' do
    let(:repo_name) { 'RevenueCat/mock-repo-name' }
    let(:pr_number) { 42 }
    let(:api_token) { 'mock-github-token' }
    let(:captured_handlers) { {} }

    before do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry) do |**kwargs|
        captured_handlers.merge!(kwargs[:error_handlers] || {})
        { status: 202, body: '{"message": "Updating pull request branch."}' }
      end
    end

    def call_update_pr_branch
      Fastlane::Helper::GitHubHelper.update_pr_branch(
        repo_name: repo_name,
        pr_number: pr_number,
        api_token: api_token
      )
    end

    it 'calls the update-branch endpoint with PUT' do
      expect(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .with(hash_including(
                http_method: 'PUT',
                path: "/repos/#{repo_name}/pulls/#{pr_number}/update-branch",
                body: {}
              ))

      call_update_pr_branch
    end

    it 'error handler for 422 raises with conflict message' do
      call_update_pr_branch

      expect { captured_handlers[422].call(body: 'validation failed') }
        .to raise_error(FastlaneCore::Interface::FastlaneError, /Cannot update.*conflicts or unexpected HEAD SHA/)
    end

    it 'error handler for unexpected status raises with status and body' do
      call_update_pr_branch

      expect { captured_handlers['*'].call(status: 500, body: 'Internal Server Error') }
        .to raise_error(FastlaneCore::Interface::FastlaneError, /500.*Internal Server Error/)
    end

    it 'propagates network errors' do
      allow(Fastlane::Helper::GitHubHelper).to receive(:github_api_call_with_retry)
        .and_raise(StandardError.new("Connection refused"))

      expect { call_update_pr_branch }.to raise_error(StandardError, /Connection refused/)
    end
  end
end
