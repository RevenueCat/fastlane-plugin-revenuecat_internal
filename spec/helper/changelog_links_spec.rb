describe Fastlane::Helper::ChangelogLinks do
  let(:links) { described_class.new('purchases_internal', 'purchases') }
  let(:public_sha) { 'a' * 40 }
  let(:source_sha) { 'b' * 40 }
  let(:mirrored_sha) { 'c' * 40 }
  let(:entry_class) { Fastlane::Helper::VersioningHelper::ChangelogEntry }
  let(:pull_request) { { 'number' => 13, 'merge_commit_sha' => source_sha, 'merged_at' => '2026-11-24T12:00:00Z' } }
  let(:credit) { ' via Jane Doe (@jane-doe)' }
  let(:public_link) { "([`aaaaaaa`](https://github.com/RevenueCat/purchases/commit/#{public_sha}))" }
  let(:internal_link) { '([RevenueCat/purchases_internal#13](https://github.com/RevenueCat/purchases_internal/pull/13))' }
  let(:snapshot_link) { '([public release snapshot](https://github.com/RevenueCat/purchases/tree/refs/tags/2.0.1))' }
  let(:git_status) { instance_double(Process::Status, success?: true) }
  let(:git_history) { "#{public_sha}\t#{source_sha}\0#{mirrored_sha}\t\0" }

  before do
    allow(Open3).to receive(:capture3)
      .with(hash_including('GIT_TERMINAL_PROMPT' => '0'), 'git', '-c', 'credential.helper=', '-c', 'core.askPass=', '-c', 'http.lowSpeedLimit=1', '-c', 'http.lowSpeedTime=30',
            'clone', '--quiet', '--bare', '--single-branch', '--no-tags', '--filter=tree:0', 'https://github.com/RevenueCat/purchases.git', '.', chdir: anything, binmode: true)
      .and_return(['', '', git_status])
    allow(Open3).to receive(:capture3)
      .with(anything, 'git', 'log', '-z', '--format=%H%x09%(trailers:key=GitOrigin-RevId,valueonly,unfold,separator=%x2C)', chdir: anything, binmode: true)
      .and_return([git_history, '', git_status])
  end

  it 'links the public commit and puts the internal PR before nested dependency notes' do
    entry = entry_class.new(title: 'Update dependencies', pr_reference: '#13', attribution: credit, source_sha: source_sha, pull_request: pull_request,
                            extra_notes: "\n  * [iOS 5.0](https://example.test/ios)")

    expect(links.line(entry)).to eq("* Update dependencies #{public_link}#{credit} #{internal_link}\n  * [iOS 5.0](https://example.test/ios)")
  end

  it 'uses a legacy mirrored SHA for a commit without a PR' do
    entry = entry_class.new(title: 'Fix a typo', attribution: ' via Jane Doe', source_sha: mirrored_sha)

    expect(links.line(entry)).to eq("* Fix a typo ([`ccccccc`](https://github.com/RevenueCat/purchases/commit/#{mirrored_sha})) via Jane Doe")
  end

  it 'links a mirrored PR in the repository it was merged in' do
    entry = entry_class.new(title: 'Fix a typo', pr_reference: 'RevenueCat/purchases-ios_internal#13', attribution: credit, source_sha: source_sha,
                            pull_request: pull_request, pull_request_repo: 'RevenueCat/purchases-ios_internal')

    expect(links.line(entry)).to eq("* Fix a typo #{public_link}#{credit} ([RevenueCat/purchases-ios_internal#13](https://github.com/RevenueCat/purchases-ios_internal/pull/13))")
  end

  context 'with a PR imported from a public PR' do
    let(:bot_credit) { ' via rc-public-pr-import (@rc-public-pr-import[bot])' }
    let(:import_body) { "Imports https://github.com/RevenueCat/purchases/pull/42 by @contributor at #{'e' * 40}, approved by @reviewer.\n\nMerging this exports the change." }
    let(:imported_pr) { pull_request.merge('body' => import_body) }
    let(:public_pr_link) { '([RevenueCat/purchases#42](https://github.com/RevenueCat/purchases/pull/42))' }
    let(:rendered_bot_credit) { ' via rc-public-pr-import (@rc-public-pr-import\\[bot\\])' }

    def imported_line(title, pull_request)
      links.line(entry_class.new(title: title, pr_reference: '#13', attribution: bot_credit, source_sha: source_sha, pull_request: pull_request))
    end

    it 'credits the contributor and the approver instead of the import bot' do
      expect(imported_line('Fix a typo (RevenueCat/purchases#42) via @contributor', imported_pr))
        .to eq("* \\[EXTERNAL\\] Fix a typo #{public_link} via **@contributor** #{public_pr_link} via @reviewer #{internal_link}")
    end

    it 'does not repeat an [EXTERNAL] prefix added to the title' do
      expect(imported_line('[EXTERNAL] Fix a typo (RevenueCat/purchases#42) via @contributor', imported_pr))
        .to eq("* \\[EXTERNAL\\] Fix a typo #{public_link} via **@contributor** #{public_pr_link} via @reviewer #{internal_link}")
    end

    it 'keeps the entry as it is when the title no longer names the public PR' do
      expect(imported_line('Fix a typo', imported_pr)).to eq("* Fix a typo #{public_link}#{rendered_bot_credit} #{internal_link}")
    end

    it 'keeps a title that looks like an import when the body is not one' do
      expect(imported_line('Fix a typo (RevenueCat/purchases#42) via @contributor', pull_request))
        .to eq("* Fix a typo (RevenueCat/purchases#42) via @contributor #{public_link}#{rendered_bot_credit} #{internal_link}")
    end

    it 'keeps the entry as it is when the body imports another public PR' do
      expect(imported_line('Fix a typo (RevenueCat/purchases#43) via @contributor', imported_pr))
        .to eq("* Fix a typo (RevenueCat/purchases#43) via @contributor #{public_link}#{rendered_bot_credit} #{internal_link}")
    end
  end

  it 'renders titles and authors as text while retaining the generated links' do
    title = "Fix [reference](https://example.test)\n* Update <tag>\u202e"
    entry = entry_class.new(title: title, pr_reference: '#13', attribution: " via Jane\n* Doe (@jane-doe)", source_sha: source_sha, pull_request: pull_request)

    expect(links.line(entry)).to eq("* Fix \\[reference\\](https://example.test) \\* Update \\<tag\\> #{public_link} via Jane \\* Doe (@jane-doe) #{internal_link}")
  end

  it 'keeps references that name their repository linkable and escapes bare ones' do
    title = 'Follow up on RevenueCat/purchases-ios_internal#41 and #42'
    entry = entry_class.new(title: title, pr_reference: '#13', attribution: credit, source_sha: source_sha, pull_request: pull_request)

    expect(links.line(entry)).to eq("* Follow up on RevenueCat/purchases-ios_internal#41 and \\#42 #{public_link}#{credit} #{internal_link}")
  end

  it 'preserves a code span and an intraword underscore in a title' do
    entry = entry_class.new(title: 'add `CheckpointResult` result_container', pr_reference: '#13', attribution: credit, source_sha: source_sha, pull_request: pull_request)

    expect(links.line(entry)).to eq("* add `CheckpointResult` result_container #{public_link}#{credit} #{internal_link}")
  end

  it 'escapes unmatched backticks before appending the commit link' do
    entry = entry_class.new(title: 'add `CheckpointResult', pr_reference: '#13', attribution: credit, source_sha: source_sha, pull_request: pull_request)

    expect(links.line(entry)).to eq("* add \\`CheckpointResult #{public_link}#{credit} #{internal_link}")
  end

  it 'warns and keeps the verified PR link when the public commit is missing' do
    missing_sha = 'd' * 40
    entry = entry_class.new(title: 'Fix a typo', pr_reference: '#13', attribution: credit, source_sha: missing_sha, pull_request: pull_request.merge('merge_commit_sha' => missing_sha))
    expect(FastlaneCore::UI).to receive(:important).with(/Source commit #{missing_sha} has no match.*without a public commit link/)

    expect(links.line(entry)).to eq("* Fix a typo#{credit} #{internal_link}")
  end

  context 'when generating a hotfix' do
    let(:links) { described_class.new('purchases_internal', 'purchases', snapshot_tag: '2.0.1') }

    it 'logs the missing match and links the release tag' do
      missing_sha = 'd' * 40
      entry = entry_class.new(title: 'Fix a typo', pr_reference: '#13', attribution: credit, source_sha: missing_sha, pull_request: pull_request.merge('merge_commit_sha' => missing_sha))
      expect(FastlaneCore::UI).to receive(:important).with(/Source commit #{'d' * 40} has no match.*Using the public release snapshot for hotfix 2\.0\.1/)

      expect(links.line(entry)).to eq("* Fix a typo #{snapshot_link}#{credit} #{internal_link}")
    end
  end

  context 'when two exports claim the same source SHA' do
    let(:git_history) { "#{public_sha}\t#{source_sha}\0#{mirrored_sha}\t#{source_sha}\0" }

    it 'warns and omits the public commit link for an ambiguous mapping' do
      entry = entry_class.new(title: 'Fix a typo', pr_reference: '#13', attribution: credit, source_sha: source_sha, pull_request: pull_request)
      expect(FastlaneCore::UI).to receive(:important).with(/Multiple commits.*claim source SHA #{source_sha}/)

      expect(links.line(entry)).to eq("* Fix a typo#{credit} #{internal_link}")
    end
  end

  context 'when a trailer references a commit that is itself public' do
    let(:git_history) { "#{public_sha}\t#{mirrored_sha}\0#{mirrored_sha}\t\0" }

    it 'uses the exact SHA' do
      entry = entry_class.new(title: 'Fix a typo', attribution: ' via Jane Doe', source_sha: mirrored_sha)

      expect(links.line(entry)).to include("/commit/#{mirrored_sha}")
    end
  end

  context 'when a trailer contains multiple values or a continuation' do
    let(:git_history) { "#{public_sha}\t#{source_sha},#{mirrored_sha}\0#{mirrored_sha}\tinvalid\n#{public_sha}\t#{source_sha}\0" }

    it 'ignores the invalid origin values' do
      entry = entry_class.new(title: 'Fix a typo', pr_reference: '#13', attribution: credit, source_sha: source_sha, pull_request: pull_request)

      expect(links.line(entry)).to eq("* Fix a typo#{credit} #{internal_link}")
    end
  end

  context 'when the public Git read fails' do
    let(:git_status) { instance_double(Process::Status, success?: false) }

    it 'warns once and retains entries and their verified PR links' do
      entry = entry_class.new(title: 'Fix a typo', pr_reference: '#13', attribution: credit, source_sha: source_sha, pull_request: pull_request)
      expect(FastlaneCore::UI).to receive(:important).with(%r{Could not read public commit history from .*/purchases}).once

      2.times { expect(links.line(entry)).to eq("* Fix a typo#{credit} #{internal_link}") }
    end

    context 'when generating a hotfix' do
      let(:links) { described_class.new('purchases_internal', 'purchases', snapshot_tag: '2.0.1') }

      it 'still links the release tag' do
        entry = entry_class.new(title: 'Fix a typo', pr_reference: '#13', attribution: credit, source_sha: source_sha, pull_request: pull_request)
        allow(FastlaneCore::UI).to receive(:important)

        expect(links.line(entry)).to eq("* Fix a typo #{snapshot_link}#{credit} #{internal_link}")
        expect(FastlaneCore::UI).to have_received(:important).with(/Public commit history is unavailable for source commit #{source_sha}.*hotfix 2\.0\.1/)
      end
    end
  end

  it 'identifies an invalid public repository name and its value' do
    expect { described_class.new('purchases_internal', '../another-repo') }
      .to raise_error(FastlaneCore::Interface::FastlaneError, 'Invalid public repository name (public_repo_name) "../another-repo". Pass a GitHub repository name without an owner.')
  end

  it 'identifies an invalid internal repository name and its value' do
    expect { described_class.new('RevenueCat/purchases_internal', 'purchases') }
      .to raise_error(FastlaneCore::Interface::FastlaneError, 'Invalid internal repository name (repo_name) "RevenueCat/purchases_internal". Pass a GitHub repository name without an owner.')
  end
end
