AppendPhcVersionIfNecessaryParams = Struct.new(
  :interactive,
  :append_on_confirmation,
  :append_phc_version_if_next_version_is_not_prerelease,
  :include_prereleases,
  :hybrid_common_version,
  :new_version_number,
  :expected_version,
  keyword_init: true
)

describe Fastlane::Helper::VersioningHelper do
  before(:each) do
    allow(Fastlane::Actions).to receive(:git_branch).and_return('main')
    # Commits with no associated PR are the default; the specs that exercise the
    # commit-association lookup override this stub.
    allow(Fastlane::Actions::GithubApiAction).to receive(:run)
      .with(hash_including(path: %r{/commits/[0-9a-f]+/pulls\z}))
      .and_return({ body: '[]' })
  end

  let(:all_existing_tags) { ['0.1.0', '0.1.1', '1.11.0', '1.1.1.1', '1.1.1-alpha.1', '1.10.1'] }

  describe '.auto_generate_changelog' do
    let(:server_url) { 'https://api.github.com' }
    let(:http_method) { 'GET' }
    let(:get_commits_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release.json") }
    end
    let(:get_commits_response_features) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release_features.json") }
    end
    let(:get_commit_1_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_commit_2_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_0e67cdb1c7582ce3e2fd00367acc24db6242c6d6.json") }
    end
    let(:get_commit_3_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_cfdd80f73d8c91121313d72227b4cbe283b57c1e.json") }
    end
    let(:get_commit_4_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_9a289e554fe384e6987b086fad047671058cf044.json") }
    end
    let(:get_commit_5_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_1625e195a117ad0435864dc8a561e6a0c6052bdf.json") }
    end
    let(:get_commit_6_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_2625e195a117ad0435864dc8a561e6a0c6052bda.json") }
    end
    let(:get_commit_7_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_3625e195a117ad0435864dc8a561e6a0c6052bdf.json") }
    end
    let(:get_commit_8_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_4625e195a117ad0435864dc8a561e6a0c6052bdd.json") }
    end
    let(:get_commit_9_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_5625e195a117ad0435864dc8a561e6a0c6052bda.json") }
    end
    let(:get_commit_923_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_9237147947bcbce00f36ae3ab51acccc54690782.json") }
    end
    let(:get_commit_592_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_5920c32646f918a2484da8aa38ccc5e9337cc449.json") }
    end
    let(:get_commit_323_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_32320acc1d6afae30a965d7add32700313123431.json") }
    end
    let(:get_commit_757_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_75763d3f1604aa5d633e70e46299b1f2813cb163.json") }
    end
    let(:duplicate_items_get_commit_2_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/duplicate_items_get_commit_sha_0e67cdb1c7582ce3e2fd00367acc24db6242c6d6.json") }
    end
    let(:breaking_get_commit_1_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/breaking_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:no_label_get_commit_1_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/no_label_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_commits_response_no_pr) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release_commit_with_no_pr.json") }
    end
    let(:get_commit_no_items) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_4ceaceb20e700b92197daf8904f5c4e226625d8a.json") }
    end
    let(:get_commits_response_hybrid) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release_hybrid.json") }
    end
    let(:purchases_android_releases) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/purchases_android_releases.json") }
    end
    let(:purchases_ios_releases) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/purchases_ios_releases.json") }
    end
    let(:versions_path) { "#{File.dirname(__FILE__)}/../test_files/VERSIONS.md" }
    let(:unity_versions_path) { "#{File.dirname(__FILE__)}/../test_files/VERSIONS_unity.md" }
    let(:empty_versions_path) { "#{File.dirname(__FILE__)}/../test_files/VERSIONS_empty.md" }
    let(:broken_versions_path) { "#{File.dirname(__FILE__)}/../test_files/VERSIONS_broken.md" }
    let(:hybrid_common_version) { '4.5.3' }

    let(:hashes_to_responses) do
      {
        'a72c0435ecf71248f311900475e881cc07ac2eaf' => get_commit_1_response,
        '0e67cdb1c7582ce3e2fd00367acc24db6242c6d6' => get_commit_2_response,
        'cfdd80f73d8c91121313d72227b4cbe283b57c1e' => get_commit_3_response,
        '9a289e554fe384e6987b086fad047671058cf044' => get_commit_4_response,
        '1625e195a117ad0435864dc8a561e6a0c6052bdf' => get_commit_5_response
      }
    end

    let(:hashes_to_responses_wip) do
      {
        'a72c0435ecf71248f311900475e881cc07ac2eaf' => get_commit_1_response,
        'cfdd80f73d8c91121313d72227b4cbe283b57c1e' => get_commit_3_response,
        '3625e195a117ad0435864dc8a561e6a0c6052bdf' => get_commit_6_response,
        '2625e195a117ad0435864dc8a561e6a0c6052bda' => get_commit_7_response,
        '4625e195a117ad0435864dc8a561e6a0c6052bdd' => get_commit_8_response,
        '5625e195a117ad0435864dc8a561e6a0c6052bda' => get_commit_9_response
      }
    end

    let(:hashes_to_responses_hybrid) do
      {
        '32320acc1d6afae30a965d7add32700313123431' => get_commit_323_response,
        '5920c32646f918a2484da8aa38ccc5e9337cc449' => get_commit_592_response,
        '9237147947bcbce00f36ae3ab51acccc54690782' => get_commit_923_response,
        '75763d3f1604aa5d633e70e46299b1f2813cb163' => get_commit_757_response
      }
    end

    it 'generates changelog automatically from github commits' do
      setup_commit_search_stubs(hashes_to_responses)
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil,
        nil,
        '4.6.0'
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### ✨ New Features\n" \
                              "* added a log when `autoSyncPurchases` is disabled (#1749) via aboedo (@aboedo)\n" \
                              "### 🐞 Bugfixes\n" \
                              "* Fix replace version without prerelease modifiers (#1751) via Toni Rico (@tonidero)\n\n" \
                              "## RevenueCatUI SDK\n" \
                              "### 🖼 Paywalls\n" \
                              "#### ✨ New Features\n" \
                              "* `Paywalls`: multi-package horizontal template (#2949) via Toni Rico (@tonidero)\n\n" \
                              "### 🔄 Other Changes\n" \
                              "* `PostReceiptDataOperation`: replaced receipt `base64` with `hash` for cache key (#2199) via Toni Rico (@tonidero)")
    end

    it 'generates the same changelog from the SDK folder commits since its release tag' do
      setup_commit_search_stubs(hashes_to_responses)
      changelog_from_github = Fastlane::Helper::VersioningHelper.auto_generate_changelog('mock-repo-name', 'mock-github-token', 0, false, nil, nil, '4.6.0')

      stub_release_tags('cordova/', all_existing_tags.map { |tag| "cordova/#{tag}" })
      stub_project_folder_commits('cordova/1.11.0', get_commits_response)
      expect(Fastlane::Actions::GithubApiAction).not_to receive(:run).with(hash_including(path: %r{/compare/}))
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog('mock-repo-name', 'mock-github-token', 0, false, nil, nil, '4.6.0')

      expect(changelog).to eq(changelog_from_github)
    end

    it 'attributes commits mirrored into the monorepo to the PRs of the repo they come from' do
      allow(Fastlane::Actions).to receive(:sh).with('git fetch --tags -f')
      stub_release_tags('cordova/', %w[cordova/1.11.0])
      stub_mirrored_commits('cordova/1.11.0', [
                              mirrored_commit('feat: add a thing (RevenueCat/cordova-plugin-purchases_internal#40)', 'Jane Doe', '1111111111111111111111111111111111111111'),
                              mirrored_commit('fix: fix a thing (RevenueCat/cordova-plugin-purchases_internal#41)', 'John Doe', '2222222222222222222222222222222222222222')
                            ])
      stub_mirrored_pr(40, 'feat: add a thing', 'janedoe', 'pr:feat', '1111111111111111111111111111111111111111')
      stub_mirrored_pr(41, 'fix: fix a thing', 'johndoe', 'pr:fix', '2222222222222222222222222222222222222222')
      expect(Fastlane::Actions::GithubApiAction).not_to receive(:run).with(hash_including(path: %r{/search/issues}))

      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog('purchases', 'mock-github-token', 0, false, nil, nil, '4.6.0')

      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### ✨ New Features\n" \
                              "* feat: add a thing (RevenueCat/cordova-plugin-purchases_internal#40) via Jane Doe (@janedoe)\n" \
                              "### 🐞 Bugfixes\n" \
                              "* fix: fix a thing (RevenueCat/cordova-plugin-purchases_internal#41) via John Doe (@johndoe)")
    end

    it 'uses owner/repo#number in changelog lines when cross_repo_pr_reference is set' do
      setup_commit_search_stubs(hashes_to_responses)
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil,
        nil,
        '4.6.0',
        cross_repo_pr_reference: 'RevenueCat/mock-repo-name'
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### ✨ New Features\n" \
                              "* added a log when `autoSyncPurchases` is disabled (RevenueCat/mock-repo-name#1749) via aboedo (@aboedo)\n" \
                              "### 🐞 Bugfixes\n" \
                              "* Fix replace version without prerelease modifiers (RevenueCat/mock-repo-name#1751) via Toni Rico (@tonidero)\n\n" \
                              "## RevenueCatUI SDK\n" \
                              "### 🖼 Paywalls\n" \
                              "#### ✨ New Features\n" \
                              "* `Paywalls`: multi-package horizontal template (RevenueCat/mock-repo-name#2949) via Toni Rico (@tonidero)\n\n" \
                              "### 🔄 Other Changes\n" \
                              "* `PostReceiptDataOperation`: replaced receipt `base64` with `hash` for cache key (RevenueCat/mock-repo-name#2199) via Toni Rico (@tonidero)")
    end

    it 'generates the changelog with and without PR references from one fetch' do
      setup_commit_search_stubs(hashes_to_responses)
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelogs = Fastlane::Helper::VersioningHelper.auto_generate_changelog_variants(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil,
        nil,
        '4.6.0'
      )
      expect(changelogs).to eq(
        with_pr_references: "## RevenueCat SDK\n" \
                            "### ✨ New Features\n" \
                            "* added a log when `autoSyncPurchases` is disabled (#1749) via aboedo (@aboedo)\n" \
                            "### 🐞 Bugfixes\n" \
                            "* Fix replace version without prerelease modifiers (#1751) via Toni Rico (@tonidero)\n\n" \
                            "## RevenueCatUI SDK\n" \
                            "### 🖼 Paywalls\n" \
                            "#### ✨ New Features\n" \
                            "* `Paywalls`: multi-package horizontal template (#2949) via Toni Rico (@tonidero)\n\n" \
                            "### 🔄 Other Changes\n" \
                            "* `PostReceiptDataOperation`: replaced receipt `base64` with `hash` for cache key (#2199) via Toni Rico (@tonidero)",
        without_pr_references: "## RevenueCat SDK\n" \
                               "### ✨ New Features\n" \
                               "* added a log when `autoSyncPurchases` is disabled via aboedo (@aboedo)\n" \
                               "### 🐞 Bugfixes\n" \
                               "* Fix replace version without prerelease modifiers via Toni Rico (@tonidero)\n\n" \
                               "## RevenueCatUI SDK\n" \
                               "### 🖼 Paywalls\n" \
                               "#### ✨ New Features\n" \
                               "* `Paywalls`: multi-package horizontal template via Toni Rico (@tonidero)\n\n" \
                               "### 🔄 Other Changes\n" \
                               "* `PostReceiptDataOperation`: replaced receipt `base64` with `hash` for cache key via Toni Rico (@tonidero)"
      )
    end

    it 'appends native dependencies links to the changelog with and without PR references' do
      mock_native_releases
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_android_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('5.6.6').once
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_ios_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('4.15.4').once
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelogs = Fastlane::Helper::VersioningHelper.auto_generate_changelog_variants(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        versions_path
      )
      native_links = "\s\s* [Android 5.6.6](https://github.com/RevenueCat/purchases-android/releases/tag/5.6.6)\n" \
                     "\s\s* [iOS 4.15.4](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.4)\n" \
                     "\s\s* [iOS 4.15.3](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.3)"
      expect(changelogs).to eq(
        with_pr_references: "## RevenueCat SDK\n" \
                            "### 📦 Dependency Updates\n" \
                            "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.3 (#553) via RevenueCat Git Bot (@RCGitBot)\n" \
                            "#{native_links}",
        without_pr_references: "## RevenueCat SDK\n" \
                               "### 📦 Dependency Updates\n" \
                               "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.3 via RevenueCat Git Bot (@RCGitBot)\n" \
                               "#{native_links}"
      )
    end

    it 'generates changelog automatically from github commits including feat section' do
      setup_commit_search_stubs(hashes_to_responses_wip, get_commits_response_features, 'cfdd80f73d8c91121313d72227b4cbe283b57c1e')

      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil,
        nil,
        '4.6.0'
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### ✨ New Features\n" \
                              "* added a log when `autoSyncPurchases` is disabled (#1749) via aboedo (@aboedo)\n\n" \
                              "## RevenueCatUI SDK\n" \
                              "### Customer Center\n" \
                              "#### ✨ New Features\n" \
                              "* `Customer Center`: contact support (#2949) via aboedo (@nachosoto)\n" \
                              "#### 🐞 Bugfixes\n" \
                              "* `Customer Center`: a fix (#2949) via aboedo (@nachosoto)\n" \
                              "### Paywall Components\n" \
                              "#### ✨ New Features\n" \
                              "* `Paywalls Components`: this is amazing (#2949) via aboedo (@nachosoto)\n" \
                              "* `Paywalls Components`: another amazing thing (#2949) via aboedo (@nachosoto)")
    end

    it 'includes native dependencies links automatically' do
      mock_native_releases
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_android_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('5.6.6').once
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_ios_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('4.15.4').once
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        versions_path
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 📦 Dependency Updates\n" \
                              "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.3 (#553) via RevenueCat Git Bot (@RCGitBot)\n" \
                              "\s\s* [Android 5.6.6](https://github.com/RevenueCat/purchases-android/releases/tag/5.6.6)\n" \
                              "\s\s* [iOS 4.15.4](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.4)\n" \
                              "\s\s* [iOS 4.15.3](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.3)")
    end

    it 'includes native dependencies links automatically. Also works for unity style VERSIONS.md' do
      mock_native_releases
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")

      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_android_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('5.6.6').once
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_ios_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('4.15.4').once
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        unity_versions_path
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 📦 Dependency Updates\n" \
                              "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.3 (#553) via RevenueCat Git Bot (@RCGitBot)\n" \
                              "\s\s* [Android 5.6.6](https://github.com/RevenueCat/purchases-android/releases/tag/5.6.6)\n" \
                              "\s\s* [iOS 4.15.4](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.4)\n" \
                              "\s\s* [iOS 4.15.3](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.3)")
    end

    it 'handles empty VERSIONS.md' do
      expect(FastlaneCore::UI).to receive(:error)
        .with("Can't detect iOS and Android version for version 4.5.3 of purchases-hybrid-common. Empty VERSIONS.md")
        .once
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")

      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        empty_versions_path
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 📦 Dependency Updates\n" \
                              "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.3 (#553) via RevenueCat Git Bot (@RCGitBot)")
    end

    it 'handles broken VERSIONS.md' do
      expect(FastlaneCore::UI).to receive(:error)
        .with("Malformed iOS version - for version 4.5.3 of purchases-hybrid-common.")
        .once
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")

      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        broken_versions_path
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 📦 Dependency Updates\n" \
                              "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.3 (#553) via RevenueCat Git Bot (@RCGitBot)")
    end

    it 'includes native dependencies links automatically. only includes new versions' do
      hybrid_common_version = '4.5.3'
      mock_native_releases
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")

      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_android_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('5.6.6').once
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_ios_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('4.15.4').once
      # Making the latest android version match the current one
      expect(File).to receive(:readlines).with(versions_path)
                                         .and_return(["| Version | iOS version | Android version | Common files version |\n",
                                                      "|---------|-------------|-----------------|----------------------|\n",
                                                      "| 4.5.3   | 4.15.2      | 5.6.6           | 4.5.2                |"])
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        versions_path
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 📦 Dependency Updates\n" \
                              "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.3 (#553) via RevenueCat Git Bot (@RCGitBot)\n" \
                              "\s\s* [iOS 4.15.4](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.4)\n" \
                              "\s\s* [iOS 4.15.3](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.3)")
    end

    it 'includes native dependencies links automatically. skips if no updates to native' do
      hybrid_common_version = '4.5.3'
      mock_native_releases
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")

      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_android_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('5.6.6').once
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_ios_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('4.15.4').once
      # Making the latest android version match the current one
      expect(File).to receive(:readlines).with(versions_path)
                                         .and_return(["| Version | iOS version | Android version | Common files version |\n",
                                                      "|---------|-------------|-----------------|----------------------|\n",
                                                      "| 4.5.3   | 4.15.4      | 5.6.6           | 4.5.2                |"])
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        versions_path
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 📦 Dependency Updates\n" \
                              "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.3 (#553) via RevenueCat Git Bot (@RCGitBot)")
    end

    it 'only appends native dependency links to the latest phc_dependencies PR' do
      mock_native_releases
      get_commits_response_multi_phc = { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release_multi_phc.json") }
      get_commit_aaa_response = { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_aaa20acc1d6afae30a965d7add32700313123431.json") }
      hashes_to_responses_multi_phc = {
        'aaa20acc1d6afae30a965d7add32700313123431' => get_commit_aaa_response,
        '32320acc1d6afae30a965d7add32700313123431' => get_commit_323_response
      }
      setup_commit_search_stubs(hashes_to_responses_multi_phc, get_commits_response_multi_phc, "32320acc1d6afae30a965d7add32700313123431")
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_android_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('5.6.6').once
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_ios_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('4.15.4').once
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        versions_path
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 📦 Dependency Updates\n" \
                              "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.3 (#553) via RevenueCat Git Bot (@RCGitBot)\n" \
                              "\s\s* [Android 5.6.6](https://github.com/RevenueCat/purchases-android/releases/tag/5.6.6)\n" \
                              "\s\s* [iOS 4.15.4](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.4)\n" \
                              "\s\s* [iOS 4.15.3](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.3)\n" \
                              "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.2 (#550) via RevenueCat Git Bot (@RCGitBot)")
    end

    it 'includes purchases-js release links when include_purchases_js is true' do
      stub_native_and_js_releases(
        js_releases: [
          { 'name' => '1.34.0', 'html_url' => 'https://github.com/RevenueCat/purchases-js/releases/tag/1.34.0' }
        ]
      )
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_js_version_for_hybrid_common_version)
        .with('4.5.2', 'mock-github-token').and_return('1.33.0').once
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_js_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('1.34.0').once
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        versions_path,
        nil,
        include_purchases_js: true
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 📦 Dependency Updates\n" \
                              "* [AUTOMATIC BUMP] Updates purchases-hybrid-common to 4.5.3 (#553) via RevenueCat Git Bot (@RCGitBot)\n" \
                              "\s\s* [Android 5.6.6](https://github.com/RevenueCat/purchases-android/releases/tag/5.6.6)\n" \
                              "\s\s* [iOS 4.15.4](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.4)\n" \
                              "\s\s* [iOS 4.15.3](https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.3)\n" \
                              "\s\s* [Web 1.34.0](https://github.com/RevenueCat/purchases-js/releases/tag/1.34.0)")
    end

    it 'does not fetch purchases-js data when include_purchases_js is false (default)' do
      mock_native_releases
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_android_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('5.6.6').once
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_ios_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('4.15.4').once
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).not_to receive(:get_js_version_for_hybrid_common_version)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        versions_path
      )
      expect(changelog).not_to include('Web ')
    end

    it 'propagates the error when the purchases-js version lookup fails (e.g. old PHC without the hybrid mappings file)' do
      stub_native_and_js_releases(js_releases: [])
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_js_version_for_hybrid_common_version)
        .with('4.5.2', 'mock-github-token').and_raise(StandardError.new('404 Not Found'))
      expect do
        Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          hybrid_common_version,
          versions_path,
          nil,
          include_purchases_js: true
        )
      end.to raise_exception(StandardError, '404 Not Found')
    end

    it 'raises a user error when the previous PHC version in VERSIONS.md is malformed and include_purchases_js is on' do
      stub_native_and_js_releases(js_releases: [])
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")
      expect(File).to receive(:readlines).with(versions_path)
                                         .and_return(["| Version | iOS version | Android version | Common files version |\n",
                                                      "|---------|-------------|-----------------|----------------------|\n",
                                                      "| 4.5.3   | 4.15.2      | 5.6.5           | not-a-version        |"])
      expect do
        Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          hybrid_common_version,
          versions_path,
          nil,
          include_purchases_js: true
        )
      end.to raise_exception(FastlaneCore::Interface::FastlaneError, /Malformed previous PHC version not-a-version/)
    end

    it 'does not append purchases-js links when the JS version did not change' do
      stub_native_and_js_releases(js_releases: [])
      setup_commit_search_stubs(hashes_to_responses_hybrid, get_commits_response_hybrid, "9237147947bcbce00f36ae3ab51acccc54690782")
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_js_version_for_hybrid_common_version)
        .with('4.5.2', 'mock-github-token').and_return('1.34.0').once
      expect(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_js_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('1.34.0').once
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        hybrid_common_version,
        versions_path,
        nil,
        include_purchases_js: true
      )
      expect(changelog).not_to include('Web ')
      expect(changelog).to include('[Android 5.6.6]')
      expect(changelog).to include('[iOS 4.15.4]')
    end

    it 'sleeps between getting commits info if passing rate limit sleep' do
      setup_commit_search_stubs(hashes_to_responses)
      expect_any_instance_of(Object).to receive(:sleep).with(3).exactly(10).times
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        3,
        false,
        nil,
        nil
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### ✨ New Features\n" \
                              "* added a log when `autoSyncPurchases` is disabled (#1749) via aboedo (@aboedo)\n" \
                              "### 🐞 Bugfixes\n" \
                              "* Fix replace version without prerelease modifiers (#1751) via Toni Rico (@tonidero)\n\n" \
                              "## RevenueCatUI SDK\n" \
                              "### 🖼 Paywalls\n" \
                              "#### ✨ New Features\n" \
                              "* `Paywalls`: multi-package horizontal template (#2949) via Toni Rico (@tonidero)\n\n" \
                              "### 🔄 Other Changes\n" \
                              "* `PostReceiptDataOperation`: replaced receipt `base64` with `hash` for cache key (#2199) via Toni Rico (@tonidero)")
    end

    context 'with filter_labels' do
      let(:admob_get_commit_1_response) do
        { body: File.read("#{File.dirname(__FILE__)}/../test_files/admob_label_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
      end

      it 'only includes PRs matching the filter label' do
        hashes = {
          'a72c0435ecf71248f311900475e881cc07ac2eaf' => admob_get_commit_1_response,
          '0e67cdb1c7582ce3e2fd00367acc24db6242c6d6' => get_commit_2_response,
          'cfdd80f73d8c91121313d72227b4cbe283b57c1e' => get_commit_3_response,
          '9a289e554fe384e6987b086fad047671058cf044' => get_commit_4_response,
          '1625e195a117ad0435864dc8a561e6a0c6052bdf' => get_commit_5_response
        }
        setup_commit_search_stubs(hashes)
        expect_any_instance_of(Object).not_to receive(:sleep)
        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          nil,
          nil,
          '4.6.0',
          filter_labels: ['pr:admob']
        )
        expect(changelog).to eq("## RevenueCat SDK\n" \
                                "### ✨ New Features\n" \
                                "* added a log when `autoSyncPurchases` is disabled (#1749) via aboedo (@aboedo)")
      end

      it 'includes PRs matching any of the filter labels' do
        hashes = {
          'a72c0435ecf71248f311900475e881cc07ac2eaf' => admob_get_commit_1_response,
          '0e67cdb1c7582ce3e2fd00367acc24db6242c6d6' => get_commit_2_response,
          'cfdd80f73d8c91121313d72227b4cbe283b57c1e' => get_commit_3_response,
          '9a289e554fe384e6987b086fad047671058cf044' => get_commit_4_response,
          '1625e195a117ad0435864dc8a561e6a0c6052bdf' => get_commit_5_response
        }
        setup_commit_search_stubs(hashes)
        expect_any_instance_of(Object).not_to receive(:sleep)
        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          nil,
          nil,
          '4.6.0',
          filter_labels: ['pr:applovin', 'pr:admob']
        )
        expect(changelog).to eq("## RevenueCat SDK\n" \
                                "### ✨ New Features\n" \
                                "* added a log when `autoSyncPurchases` is disabled (#1749) via aboedo (@aboedo)")
      end

      it 'treats empty filter_labels the same as nil' do
        setup_commit_search_stubs(hashes_to_responses)
        expect_any_instance_of(Object).not_to receive(:sleep)
        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          nil,
          nil,
          '4.6.0',
          filter_labels: []
        )
        expect(changelog).to eq("## RevenueCat SDK\n" \
                                "### ✨ New Features\n" \
                                "* added a log when `autoSyncPurchases` is disabled (#1749) via aboedo (@aboedo)\n" \
                                "### 🐞 Bugfixes\n" \
                                "* Fix replace version without prerelease modifiers (#1751) via Toni Rico (@tonidero)\n\n" \
                                "## RevenueCatUI SDK\n" \
                                "### 🖼 Paywalls\n" \
                                "#### ✨ New Features\n" \
                                "* `Paywalls`: multi-package horizontal template (#2949) via Toni Rico (@tonidero)\n\n" \
                                "### 🔄 Other Changes\n" \
                                "* `PostReceiptDataOperation`: replaced receipt `base64` with `hash` for cache key (#2199) via Toni Rico (@tonidero)")
      end

      it 'returns empty changelog when no PRs match the filter label' do
        setup_commit_search_stubs(hashes_to_responses)
        expect_any_instance_of(Object).not_to receive(:sleep)
        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          nil,
          nil,
          '4.6.0',
          filter_labels: ['pr:admob']
        )
        expect(changelog).to eq("")
      end

      it 'skips commits with no PR when filter label is set' do
        setup_tag_stubs
        mock_commits_since_last_release("4ceaceb20e700b92197daf8904f5c4e226625d8a", get_commits_response_no_pr)

        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:4ceaceb20e700b92197daf8904f5c4e226625d8a',
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return(get_commit_no_items)
        expect_any_instance_of(Object).not_to receive(:sleep)
        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          nil,
          nil,
          nil,
          filter_labels: ['pr:admob']
        )
        expect(changelog).to eq("")
      end
    end

    context 'with exclude_labels' do
      let(:admob_get_commit_1_response) do
        { body: File.read("#{File.dirname(__FILE__)}/../test_files/admob_label_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
      end

      it 'treats empty exclude_labels the same as nil' do
        setup_commit_search_stubs(hashes_to_responses)
        expect_any_instance_of(Object).not_to receive(:sleep)
        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          nil,
          nil,
          '4.6.0',
          exclude_labels: []
        )
        expect(changelog).to eq("## RevenueCat SDK\n" \
                                "### ✨ New Features\n" \
                                "* added a log when `autoSyncPurchases` is disabled (#1749) via aboedo (@aboedo)\n" \
                                "### 🐞 Bugfixes\n" \
                                "* Fix replace version without prerelease modifiers (#1751) via Toni Rico (@tonidero)\n\n" \
                                "## RevenueCatUI SDK\n" \
                                "### 🖼 Paywalls\n" \
                                "#### ✨ New Features\n" \
                                "* `Paywalls`: multi-package horizontal template (#2949) via Toni Rico (@tonidero)\n\n" \
                                "### 🔄 Other Changes\n" \
                                "* `PostReceiptDataOperation`: replaced receipt `base64` with `hash` for cache key (#2199) via Toni Rico (@tonidero)")
      end

      it 'excludes PRs matching any of the exclude labels' do
        hashes = {
          'a72c0435ecf71248f311900475e881cc07ac2eaf' => admob_get_commit_1_response,
          '0e67cdb1c7582ce3e2fd00367acc24db6242c6d6' => get_commit_2_response,
          'cfdd80f73d8c91121313d72227b4cbe283b57c1e' => get_commit_3_response,
          '9a289e554fe384e6987b086fad047671058cf044' => get_commit_4_response,
          '1625e195a117ad0435864dc8a561e6a0c6052bdf' => get_commit_5_response
        }
        setup_commit_search_stubs(hashes)
        expect_any_instance_of(Object).not_to receive(:sleep)
        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          nil,
          nil,
          '4.6.0',
          exclude_labels: ['pr:admob']
        )
        expect(changelog).to eq("## RevenueCat SDK\n" \
                                "### 🐞 Bugfixes\n" \
                                "* Fix replace version without prerelease modifiers (#1751) via Toni Rico (@tonidero)\n\n" \
                                "## RevenueCatUI SDK\n" \
                                "### 🖼 Paywalls\n" \
                                "#### ✨ New Features\n" \
                                "* `Paywalls`: multi-package horizontal template (#2949) via Toni Rico (@tonidero)\n\n" \
                                "### 🔄 Other Changes\n" \
                                "* `PostReceiptDataOperation`: replaced receipt `base64` with `hash` for cache key (#2199) via Toni Rico (@tonidero)")
      end

      it 'still includes commits with no PR when exclude_labels is set' do
        setup_tag_stubs
        mock_commits_since_last_release("4ceaceb20e700b92197daf8904f5c4e226625d8a", get_commits_response_no_pr)

        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:4ceaceb20e700b92197daf8904f5c4e226625d8a',
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return(get_commit_no_items)
        expect_any_instance_of(Object).not_to receive(:sleep)
        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          nil,
          nil,
          nil,
          exclude_labels: ['pr:admob']
        )
        expect(changelog).to eq("### 🔄 Other Changes\n" \
                                "* Updating great support link via Miguel José Carranza Guisado")
      end
    end

    it 'fails if it finds multiple commits with same sha and disambiguation does not narrow it down' do
      setup_commit_search_stubs(hashes_to_responses)
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:0e67cdb1c7582ce3e2fd00367acc24db6242c6d6',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(duplicate_items_get_commit_2_response)
      # When disambiguation can't narrow the candidates (here both items return a
      # `merge_commit_sha` that does not match the queried SHA), the helper falls
      # back to the original list and the caller errors out with the actionable
      # message that includes the matching PR numbers.
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/repos/RevenueCat/mock-repo-name/pulls/1751',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return({ body: { 'merge_commit_sha' => 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef' }.to_json })

      expect do
        Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          nil,
          nil
        )
      end.to raise_exception(StandardError, /Multiple PRs \(#1751, #1751\) match commit 0e67cdb1c7582ce3e2fd00367acc24db6242c6d6/)
    end

    it 'breaking fix is added to breaking changes section' do
      setup_commit_search_stubs(hashes_to_responses)
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:a72c0435ecf71248f311900475e881cc07ac2eaf',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(breaking_get_commit_1_response)
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil,
        nil
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 💥 Breaking Changes\n" \
                              "* added a log when `autoSyncPurchases` is disabled (#1749) via aboedo (@aboedo)\n" \
                              "### 🐞 Bugfixes\n" \
                              "* Fix replace version without prerelease modifiers (#1751) via Toni Rico (@tonidero)\n\n" \
                              "## RevenueCatUI SDK\n" \
                              "### 🖼 Paywalls\n" \
                              "#### ✨ New Features\n" \
                              "* `Paywalls`: multi-package horizontal template (#2949) via Toni Rico (@tonidero)\n\n" \
                              "### 🔄 Other Changes\n" \
                              "* `PostReceiptDataOperation`: replaced receipt `base64` with `hash` for cache key (#2199) via Toni Rico (@tonidero)")
    end

    it 'change is classified as Other Changes if pr has no label' do
      setup_commit_search_stubs(hashes_to_responses)
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:a72c0435ecf71248f311900475e881cc07ac2eaf',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(no_label_get_commit_1_response)
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil,
        nil
      )
      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 🐞 Bugfixes\n" \
                              "* Fix replace version without prerelease modifiers (#1751) via Toni Rico (@tonidero)\n\n" \
                              "## RevenueCatUI SDK\n" \
                              "### 🖼 Paywalls\n" \
                              "#### ✨ New Features\n" \
                              "* `Paywalls`: multi-package horizontal template (#2949) via Toni Rico (@tonidero)\n\n" \
                              "### 🔄 Other Changes\n" \
                              "* `PostReceiptDataOperation`: replaced receipt `base64` with `hash` for cache key (#2199) via Toni Rico (@tonidero)\n" \
                              "* added a log when `autoSyncPurchases` is disabled (#1749) via aboedo (@aboedo)")
    end

    it 'change is classified as Other Changes if commit has no pr' do
      setup_tag_stubs
      mock_commits_since_last_release("4ceaceb20e700b92197daf8904f5c4e226625d8a", get_commits_response_no_pr)

      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:4ceaceb20e700b92197daf8904f5c4e226625d8a',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(get_commit_no_items)
      expect_any_instance_of(Object).not_to receive(:sleep)
      changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil,
        nil
      )
      expect(changelog).to eq("### 🔄 Other Changes\n" \
                              "* Updating great support link via Miguel José Carranza Guisado")
    end

    context 'with fallback_pr_lookup opt-in' do
      let(:fake_sha) { 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef' }
      let(:empty_search_response) { { body: JSON.generate('items' => []) } }
      let(:commits_with_pr_ref_response) do
        {
          body: JSON.generate(
            'commits' => [
              {
                'sha' => fake_sha,
                'commit' => {
                  'author' => { 'name' => 'Antonio Pallares' },
                  'message' => "Fix flaky race condition (#42)\n\n* inner commit details"
                }
              }
            ]
          )
        }
      end
      let(:valid_pr_response) do
        {
          body: JSON.generate(
            'number' => 42,
            'title' => 'Fix flaky race condition',
            'user' => { 'login' => 'pallares' },
            'labels' => [{ 'name' => 'pr:fix' }],
            'merged_at' => '2026-04-22T12:00:00Z',
            'merge_commit_sha' => fake_sha,
            'base' => { 'ref' => 'main' }
          )
        }
      end

      before do
        setup_tag_stubs
        mock_commits_since_last_release(fake_sha, commits_with_pr_ref_response)
        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: "/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:#{fake_sha}",
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return(empty_search_response)
      end

      it 'falls back to direct PR lookup and uses PR metadata when enabled' do
        expect(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: "/repos/RevenueCat/mock-repo-name/pulls/42",
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return(valid_pr_response)
          .once

        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name', 'mock-github-token', 0, false, nil, nil, nil,
          fallback_pr_lookup: true
        )
        expect(changelog).to eq("## RevenueCat SDK\n" \
                                "### 🐞 Bugfixes\n" \
                                "* Fix flaky race condition (#42) via Antonio Pallares (@pallares)")
      end

      it 'does not hit the direct PR endpoint when disabled and classifies commit as Other' do
        expect(Fastlane::Actions::GithubApiAction).not_to receive(:run)
          .with(hash_including(path: %r{/pulls/\d+\z}))

        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name', 'mock-github-token', 0, false, nil, nil, nil
        )
        expect(changelog).to eq("### 🔄 Other Changes\n" \
                                "* Fix flaky race condition (#42) via Antonio Pallares")
      end

      it 'does not hit the direct PR endpoint when enabled but commit subject has no PR reference' do
        commits_no_pr_ref_response = {
          body: JSON.generate(
            'commits' => [
              {
                'sha' => fake_sha,
                'commit' => {
                  'author' => { 'name' => 'Antonio Pallares' },
                  'message' => "Direct push without PR reference"
                }
              }
            ]
          )
        }
        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: "/repos/RevenueCat/mock-repo-name/compare/1.11.0...#{fake_sha}",
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return(commits_no_pr_ref_response)

        expect(Fastlane::Actions::GithubApiAction).not_to receive(:run)
          .with(hash_including(path: %r{/pulls/\d+\z}))

        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name', 'mock-github-token', 0, false, nil, nil, nil,
          fallback_pr_lookup: true
        )
        expect(changelog).to eq("### 🔄 Other Changes\n" \
                                "* Direct push without PR reference via Antonio Pallares")
      end
    end

    context 'when a commit came from a stacked PR' do
      let(:stacked_sha) { 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef' }
      let(:commits_response) do
        {
          body: JSON.generate(
            'commits' => [
              {
                'sha' => stacked_sha,
                'commit' => {
                  'author' => { 'name' => 'Antonio Pallares' },
                  'message' => "Add maestro E2E test for purchase through paywall (#837)\n\n" \
                               "## Summary\nA long PR description that must not reach the changelog."
                }
              }
            ]
          )
        }
      end
      let(:associated_prs_response) do
        {
          body: JSON.generate(
            [{
              'number' => 837,
              'title' => 'Add maestro E2E test for purchase through paywall',
              'user' => { 'login' => 'ajpallares' },
              'labels' => [{ 'name' => 'pr:feat' }],
              'merged_at' => '2026-07-31T11:28:16Z',
              'merge_commit_sha' => stacked_sha,
              'base' => { 'ref' => 'e2e-tests-app' }
            }]
          )
        }
      end

      before do
        setup_tag_stubs
        mock_commits_since_last_release(stacked_sha, commits_response)
        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: "/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:#{stacked_sha}",
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return({ body: JSON.generate('items' => []) })
        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: "/repos/RevenueCat/mock-repo-name/commits/#{stacked_sha}/pulls",
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return(associated_prs_response)
      end

      it 'classifies and attributes it like any other PR, without opting in' do
        changelog = Fastlane::Helper::VersioningHelper.auto_generate_changelog(
          'mock-repo-name', 'mock-github-token', 0, false, nil, nil, nil
        )
        expect(changelog).to eq("## RevenueCat SDK\n" \
                                "### ✨ New Features\n" \
                                "* Add maestro E2E test for purchase through paywall (#837) " \
                                "via Antonio Pallares (@ajpallares)")
      end
    end

    def mock_native_releases
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: 'repos/RevenueCat/purchases-android/releases?per_page=50',
                             http_method: http_method,
                             error_handlers: anything,
                             api_token: 'mock-github-token'))
        .and_return(purchases_android_releases)
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: 'repos/RevenueCat/purchases-ios/releases?per_page=50',
                             http_method: http_method,
                             error_handlers: anything,
                             api_token: 'mock-github-token'))
        .and_return(purchases_ios_releases)
    end

    # Stubs everything `native_releases_links` needs by directly mocking the
    # release-fetch layer and the native/JS PHC version lookups. Lets tests
    # control each platform's releases independently of the big JSON fixtures.
    def stub_native_and_js_releases(js_releases:)
      allow(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_android_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('5.6.6')
      allow(Fastlane::Helper::UpdateHybridsVersionsFileHelper).to receive(:get_ios_version_for_hybrid_common_version)
        .with(hybrid_common_version, 'mock-github-token').and_return('4.15.4')
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_releases_between_tags)
        .with('mock-github-token', '5.6.5', '5.6.6', 'purchases-android')
        .and_return([
                      { 'name' => '5.6.6', 'html_url' => 'https://github.com/RevenueCat/purchases-android/releases/tag/5.6.6' }
                    ])
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_releases_between_tags)
        .with('mock-github-token', '4.15.2', '4.15.4', 'purchases-ios')
        .and_return([
                      { 'name' => '4.15.4', 'html_url' => 'https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.4' },
                      { 'name' => '4.15.3', 'html_url' => 'https://github.com/RevenueCat/purchases-ios/releases/tag/4.15.3' }
                    ])
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_releases_between_tags)
        .with('mock-github-token', anything, anything, 'purchases-js')
        .and_return(js_releases)
    end
  end

  describe '.auto_generate_changelog_variants with a public repo' do
    let(:repo_name) { 'purchases_internal' }
    let(:public_repo_name) { 'purchases' }
    let(:github_token) { 'mock-github-token' }
    let(:sha) { 'a' * 40 }
    let(:commit_message) { "Update things\n\nCommit details" }
    let(:commit) { { 'sha' => sha, 'commit' => { 'author' => { 'name' => 'Jane Doe' }, 'message' => commit_message } } }
    let(:pull_requests) { [] }
    let(:versions_file_path) { './VERSIONS.md' }
    let(:hybrid_common_version) { '4.5.3' }

    before do
      setup_tag_stubs(tags: [])
      allow(described_class).to receive(:latest_version_number_smaller_than).with('1.2.0', include_prereleases: false).and_return('1.1.0')
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_commits_since_old_version).with(github_token, '1.1.0', repo_name).and_return([commit])
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_resp_items_for_sha)
        .with(sha, github_token, 0, repo_name, 'main', fallback_commit_message: nil)
        .and_return(pull_requests)
      allow(Open3).to receive(:capture3).and_return(["#{sha}\t\0", '', instance_double(Process::Status, success?: true)])
    end

    def linked_changelogs(**options)
      described_class.auto_generate_changelog_variants(repo_name, github_token, 0, false, hybrid_common_version, versions_file_path, '1.2.0', public_repo_name: public_repo_name, **options)
    end

    it 'links a direct commit under Other Changes using the existing PR lookup' do
      expect(linked_changelogs).to eq(
        with_pr_references: "### 🔄 Other Changes\n* Update things ([`aaaaaaa`](https://github.com/RevenueCat/purchases/commit/#{sha})) via Jane Doe",
        without_pr_references: "### 🔄 Other Changes\n* Update things via Jane Doe"
      )
    end

    context 'with a commit that includes a PR number but has no PR' do
      let(:commit_message) { "Update things (#13)\n\nCommit details" }

      it 'removes the unqualified PR suffix, which would link to the public repository' do
        expect(linked_changelogs).to eq(
          with_pr_references: "### 🔄 Other Changes\n* Update things ([`aaaaaaa`](https://github.com/RevenueCat/purchases/commit/#{sha})) via Jane Doe",
          without_pr_references: "### 🔄 Other Changes\n* Update things via Jane Doe"
        )
      end
    end

    context 'with a commit mirrored into the monorepo' do
      let(:origin_sha) { '1' * 40 }
      let(:public_sha) { 'd' * 40 }

      before do
        mirrored = mirrored_commit('fix: fix a thing (RevenueCat/cordova-plugin-purchases_internal#41)', 'John Doe', origin_sha)
        allow(Fastlane::Helper::GitHubHelper).to receive(:get_commits_since_old_version).with(github_token, '1.1.0', repo_name).and_return([mirrored])
        stub_mirrored_pr(41, 'fix: fix a thing', 'johndoe', 'pr:fix', origin_sha)
        allow(Open3).to receive(:capture3).and_return(["#{public_sha}\t#{origin_sha}\0", '', instance_double(Process::Status, success?: true)])
      end

      it 'links the public commit exported from the internal commit and the PR of the internal repo' do
        expect(linked_changelogs[:with_pr_references]).to eq(
          "## RevenueCat SDK\n### 🐞 Bugfixes\n* fix: fix a thing ([`ddddddd`](https://github.com/RevenueCat/purchases/commit/#{public_sha})) via John Doe (@johndoe) " \
          "([RevenueCat/cordova-plugin-purchases_internal#41](https://github.com/RevenueCat/cordova-plugin-purchases_internal/pull/41))"
        )
      end
    end

    it 'does not link the release snapshot for a commit missing from the public history' do
      allow(Open3).to receive(:capture3).and_return(['', '', instance_double(Process::Status, success?: true)])

      expect(linked_changelogs[:with_pr_references]).to eq("### 🔄 Other Changes\n* Update things via Jane Doe")
    end

    context 'when the selected PR has a different merge SHA' do
      let(:pull_requests) do
        [{ 'number' => 13, 'title' => 'Fix behavior', 'user' => { 'login' => 'jane' }, 'labels' => [{ 'name' => 'pr:fix' }],
           'merged_at' => '2026-11-24T12:00:00Z', 'merge_commit_sha' => 'b' * 40 }]
      end

      it 'preserves the entry and its section with only a verified public commit link' do
        expect(linked_changelogs).to eq(
          with_pr_references: "## RevenueCat SDK\n### 🐞 Bugfixes\n* Fix behavior ([`aaaaaaa`](https://github.com/RevenueCat/purchases/commit/#{sha})) via Jane Doe (@jane)",
          without_pr_references: "## RevenueCat SDK\n### 🐞 Bugfixes\n* Fix behavior via Jane Doe (@jane)"
        )
      end

      it 'keeps the existing version calculation without verifying links' do
        allow(described_class).to receive(:latest_version_number).with(include_prereleases: false, current_version: '1.1.0').and_return('1.1.0')
        expect(Fastlane::Helper::GitHubHelper).not_to receive(:verified_changelog_pr)

        expect(described_class.determine_next_version_using_labels(repo_name, github_token, 0, false, '1.1.0')).to eq(['1.1.1', :patch])
      end

      it 'uses plain notes for an invalid optional repo name' do
        notes = linked_changelogs(public_repo_name: '../not-an-sdk')

        expect(notes[:with_pr_references]).to eq(notes[:without_pr_references])
        expect(notes[:with_pr_references]).to include('* Fix behavior via Jane Doe (@jane)')
      end
    end

    context 'when the selected PR is excluded from the changelog' do
      let(:pull_requests) do
        [{ 'number' => 13, 'title' => 'Internal change', 'user' => { 'login' => 'jane' }, 'labels' => [{ 'name' => 'pr:changelog_ignore' }] }]
      end

      it 'applies the existing filter before trying to look up links' do
        expect(Fastlane::Helper::GitHubHelper).not_to receive(:verified_changelog_pr)
        expect(Open3).not_to receive(:capture3)

        expect(linked_changelogs).to eq(with_pr_references: '', without_pr_references: '')
      end
    end

    context 'with a PHC dependency PR' do
      let(:pull_requests) do
        [{ 'number' => 13, 'title' => 'Update Hybrid Common', 'user' => { 'login' => 'jane' }, 'labels' => [{ 'name' => 'pr:phc_dependencies' }],
           'merged_at' => '2026-11-24T12:00:00Z', 'merge_commit_sha' => sha }]
      end

      it 'nests the native release links under the dependency entry in both variants' do
        native_links = "\n  * [iOS 5.0](https://github.com/RevenueCat/purchases-ios/releases/tag/5.0)"
        allow(described_class).to receive(:native_releases_links).with(github_token, hybrid_common_version, versions_file_path, include_purchases_js: false).and_return(native_links)
        expect(linked_changelogs).to eq(
          with_pr_references: "## RevenueCat SDK\n### 📦 Dependency Updates\n* Update Hybrid Common ([`aaaaaaa`](https://github.com/RevenueCat/purchases/commit/#{sha})) via Jane Doe (@jane) ([RevenueCat/purchases_internal#13](https://github.com/RevenueCat/purchases_internal/pull/13))#{native_links}",
          without_pr_references: "## RevenueCat SDK\n### 📦 Dependency Updates\n* Update Hybrid Common via Jane Doe (@jane)#{native_links}"
        )
      end
    end
  end

  describe '.released_pull_request_numbers' do
    let(:repo_name) { 'purchases' }
    let(:github_token) { 'mock-github-token' }

    def commit(sha)
      { 'sha' => sha, 'commit' => { 'author' => { 'name' => 'Jane Doe' }, 'message' => 'Change (#1)' } }
    end

    def pull_request(number, label)
      { 'number' => number, 'labels' => [{ 'name' => label }] }
    end

    def stub_commits(commits_to_pull_requests)
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_commits_since_old_version)
        .with(github_token, '1.1.0', repo_name).and_return(commits_to_pull_requests.keys)
      commits_to_pull_requests.each do |commit, pull_requests|
        allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_resp_items_for_sha)
          .with(commit['sha'], github_token, 0, repo_name, 'main', fallback_commit_message: commit['commit']['message'])
          .and_return(pull_requests)
      end
    end

    before do
      setup_tag_stubs(tags: [])
      allow(described_class).to receive(:latest_version_number_smaller_than).with('1.2.0', include_prereleases: false).and_return('1.1.0')
      allow(Fastlane::Actions).to receive(:git_branch).and_return('HEAD')
      allow(Fastlane::Actions).to receive(:sh).with('git', 'rev-parse', 'HEAD', /\^\{commit\}\z/, log: false).and_return("#{'a' * 40}\n#{'a' * 40}\n")
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(path: "/repos/RevenueCat/#{repo_name}"))
        .and_return({ body: { 'default_branch' => 'main' }.to_json })
    end

    it 'fails before reading any commit when HEAD is not the release tag' do
      allow(Fastlane::Actions).to receive(:sh).with('git', 'rev-parse', 'HEAD', '1.2.0^{commit}', log: false).and_return("#{'b' * 40}\n#{'a' * 40}\n")
      expect(Fastlane::Helper::GitHubHelper).not_to receive(:get_commits_since_old_version)

      expect { described_class.released_pull_request_numbers(repo_name, github_token, 0, '1.2.0') }
        .to raise_error(FastlaneCore::Interface::FastlaneError, /Check out 1\.2\.0/)
    end

    it 'returns the PRs of the commits since the previous version, hidden changelog types included' do
      stub_commits(commit('a' * 40) => [pull_request(10, 'pr:feat')],
                   commit('b' * 40) => [pull_request(11, 'pr:changelog_ignore')],
                   commit('c' * 40) => [pull_request(10, 'pr:feat')])

      expect(described_class.released_pull_request_numbers(repo_name, github_token, 0, '1.2.0')).to eq([10, 11])
    end

    it 'finds a PR that only the commit subject points to' do
      sha = 'a' * 40
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_commits_since_old_version)
        .with(github_token, '1.1.0', repo_name).and_return([commit(sha)])
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(path: "/repos/RevenueCat/#{repo_name}/commits/#{sha}/pulls")).and_return({ body: '[]' })
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(path: %r{/search/issues})).and_return({ body: '{"items": []}' })
      merged_pull_request = pull_request(1, 'pr:fix').merge('merged_at' => '2026-12-22T16:52:29Z', 'merge_commit_sha' => sha, 'base' => { 'ref' => 'main' })
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(path: "/repos/RevenueCat/#{repo_name}/pulls/1")).and_return({ body: merged_pull_request.to_json })

      expect(described_class.released_pull_request_numbers(repo_name, github_token, 0, '1.2.0')).to eq([1])
    end

    it 'leaves out release PRs' do
      stub_commits(commit('a' * 40) => [pull_request(10, 'pr:fix')],
                   commit('b' * 40) => [pull_request(12, 'pr:next_release')])

      expect(described_class.released_pull_request_numbers(repo_name, github_token, 0, '1.2.0')).to eq([10])
    end

    it 'leaves out commits without exactly one PR' do
      stub_commits(commit('a' * 40) => [pull_request(10, 'pr:fix')],
                   commit('b' * 40) => [],
                   commit('c' * 40) => [pull_request(13, 'pr:fix'), pull_request(14, 'pr:fix')])

      expect(described_class.released_pull_request_numbers(repo_name, github_token, 0, '1.2.0')).to eq([10])
    end

    it 'starts a prerelease from the previous prerelease, as its changelog does' do
      allow(described_class).to receive(:latest_version_number_smaller_than).with('1.2.0-beta.2', include_prereleases: true).and_return('1.1.0')
      stub_commits(commit('a' * 40) => [pull_request(10, 'pr:feat')])

      expect(described_class.released_pull_request_numbers(repo_name, github_token, 0, '1.2.0-beta.2')).to eq([10])
    end

    it 'leaves out commits mirrored from another repo' do
      origin_sha = '1' * 40
      mirrored = mirrored_commit('fix: fix a thing (RevenueCat/cordova-plugin-purchases_internal#41)', 'John Doe', origin_sha)
      stub_mirrored_pr(41, 'fix: fix a thing', 'johndoe', 'pr:fix', origin_sha)
      stub_commits(commit('e' * 40) => [pull_request(10, 'pr:fix')], mirrored => [])

      expect(described_class.released_pull_request_numbers(repo_name, github_token, 0, '1.2.0')).to eq([10])
    end

    it 'attributes a hotfix cherry-pick to the PR of the commit it was picked from' do
      picked_sha = 'f' * 40
      cherry_pick = { 'sha' => 'a' * 40, 'commit' => { 'message' => "Change (#1)\n\n(cherry picked from commit #{picked_sha})" } }
      stub_commits(cherry_pick => [])
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_resp_items_for_sha)
        .with(picked_sha, github_token, 0, repo_name, 'main', fallback_commit_message: cherry_pick['commit']['message'])
        .and_return([pull_request(10, 'pr:fix')])

      expect(described_class.released_pull_request_numbers(repo_name, github_token, 0, '1.2.0')).to eq([10])
    end

    it 'attributes a cherry-pick of a cherry-pick to the PR of the commit picked last' do
      picked_sha = 'f' * 40
      cherry_pick = { 'sha' => 'a' * 40, 'commit' => { 'message' => "Change (#1)\n\n(cherry picked from commit #{'e' * 40})\n(cherry picked from commit #{picked_sha})" } }
      stub_commits(cherry_pick => [])
      allow(Fastlane::Helper::GitHubHelper).to receive(:get_pr_resp_items_for_sha)
        .with(picked_sha, github_token, 0, repo_name, 'main', fallback_commit_message: cherry_pick['commit']['message'])
        .and_return([pull_request(10, 'pr:fix')])

      expect(described_class.released_pull_request_numbers(repo_name, github_token, 0, '1.2.0')).to eq([10])
    end

    it 'leaves the changelog of a cherry-pick without a PR under Other Changes' do
      picked_sha = 'f' * 40
      cherry_pick = { 'sha' => 'a' * 40, 'commit' => { 'author' => { 'name' => 'Jane Doe' }, 'message' => "Change (#1)\n\n(cherry picked from commit #{picked_sha})" } }
      stub_commits(cherry_pick => [])
      allow(Fastlane::Actions).to receive(:git_branch).and_return('main')
      expect(Fastlane::Helper::GitHubHelper).not_to receive(:get_pr_resp_items_for_sha).with(picked_sha, any_args)

      changelog = described_class.auto_generate_changelog(repo_name, github_token, 0, false, nil, nil, '1.2.0', fallback_pr_lookup: true)

      expect(changelog).to eq("### 🔄 Other Changes\n* Change (#1) via Jane Doe")
    end

    it 'keeps the PR of a commit that mentions a cherry-pick when the commit has its own PR' do
      squashed = { 'sha' => 'a' * 40, 'commit' => { 'message' => "Change (#11)\n\n(cherry picked from commit #{'f' * 40})" } }
      stub_commits(squashed => [pull_request(11, 'pr:fix')])

      expect(described_class.released_pull_request_numbers(repo_name, github_token, 0, '1.2.0')).to eq([11])
    end
  end

  describe '.changelog_for_dependency_update' do
    it 'preserves trusted Markdown from the Fastfile callback in linked hotfixes' do
      links = Fastlane::Helper::ChangelogLinks.new('purchases_internal', 'purchases', snapshot_tag: '2.0.1')
      entry = "Update [iOS](https://example.test/ios) and `native_version`\n  * [Details](https://example.test/details)"

      changelog = described_class.changelog_for_dependency_update(entry, links: links)

      expect(changelog).to eq(<<~MARKDOWN.chomp)
        ## RevenueCat SDK
        ### 📦 Dependency Updates
        * Update [iOS](https://example.test/ios) and `native_version` ([public release snapshot](https://github.com/RevenueCat/purchases/tree/refs/tags/2.0.1))
          * [Details](https://example.test/details)
      MARKDOWN
    end
  end

  describe '.changelog_for_pull_request' do
    def pull_request(labels)
      {
        'number' => 1751,
        'title' => 'Fix replace version without prerelease modifiers',
        'user' => { 'login' => 'jane-doe' },
        'labels' => labels.map { |label| { 'name' => label } }
      }
    end

    it 'puts a fix in the Bugfixes section' do
      changelog = Fastlane::Helper::VersioningHelper.changelog_for_pull_request(pull_request(['pr:fix']), 'Jane Doe')

      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 🐞 Bugfixes\n" \
                              "* Fix replace version without prerelease modifiers (#1751) via Jane Doe (@jane-doe)")
    end

    it 'puts a RevenueCatUI fix with a feature label in its functionality section' do
      changelog = Fastlane::Helper::VersioningHelper.changelog_for_pull_request(pull_request(['pr:fix', 'pr:RevenueCatUI', 'feat:Paywalls']), 'Jane Doe')

      expect(changelog).to eq("## RevenueCatUI SDK\n" \
                              "### Paywalls\n" \
                              "#### 🐞 Bugfixes\n" \
                              "* Fix replace version without prerelease modifiers (#1751) via Jane Doe (@jane-doe)")
    end

    it 'puts an unlabeled pull request in Other Changes' do
      changelog = Fastlane::Helper::VersioningHelper.changelog_for_pull_request(pull_request([]), 'Jane Doe')

      expect(changelog).to eq("### 🔄 Other Changes\n" \
                              "* Fix replace version without prerelease modifiers (#1751) via Jane Doe (@jane-doe)")
    end

    it 'leaves out the PR reference when asked to' do
      changelog = Fastlane::Helper::VersioningHelper.changelog_for_pull_request(pull_request(['pr:fix']), 'Jane Doe', include_pr_references: false)

      expect(changelog).to eq("## RevenueCat SDK\n" \
                              "### 🐞 Bugfixes\n" \
                              "* Fix replace version without prerelease modifiers via Jane Doe (@jane-doe)")
    end

    it 'returns an empty changelog for a pull request excluded from changelogs' do
      changelog = Fastlane::Helper::VersioningHelper.changelog_for_pull_request(pull_request(['pr:fix', 'pr:changelog_ignore']), 'Jane Doe')

      expect(changelog).to eq('')
    end
  end

  describe '.determine_next_version_using_labels' do
    let(:repo_name) { 'purchases-ios' }
    let(:server_url) { 'https://api.github.com' }
    let(:http_method) { 'GET' }
    let(:get_commits_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release.json") }
    end
    let(:get_commits_response_patch) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release_patch_changes.json") }
    end
    let(:get_commits_response_skip) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release_skip_release.json") }
    end
    let(:get_commits_response_no_pr) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release_commit_with_no_pr.json") }
    end
    let(:get_commits_response_no_pr_more_commits) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commits_since_last_release_commit_with_no_pr_with_more_commits.json") }
    end
    let(:get_feat_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_fix_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_0e67cdb1c7582ce3e2fd00367acc24db6242c6d6.json") }
    end
    let(:get_paywalls_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_1625e195a117ad0435864dc8a561e6a0c6052bdf.json") }
    end
    let(:get_perf_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_9a289e554fe384e6987b086fad047671058cf044.json") }
    end
    let(:get_next_release_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_cfdd80f73d8c91121313d72227b4cbe283b57c1e.json") }
    end
    let(:get_breaking_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/breaking_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_minor_label_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/minor_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_patch_label_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/patch_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_changelog_ignore_label_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/changelog_ignore_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_changelog_ignore_and_fix_label_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/changelog_ignore_and_fix_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_changelog_ignore_and_other_label_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/changelog_ignore_and_other_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_dependencies_label_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/dependencies_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_dependencies_and_force_patch_label_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/dependencies_and_force_patch_get_commit_sha_a72c0435ecf71248f311900475e881cc07ac2eaf.json") }
    end
    let(:get_ci_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_819dc620db5608fb952c852038a3560554161707.json") }
    end
    let(:get_build_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_7d77decbcc9098145d1efd4c2de078b6121c8906.json") }
    end
    let(:get_refactor_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_6d37c766b6da55dcab67c201c93ba3d4ca538e55.json") }
    end
    let(:get_duplicate_items_fix_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/duplicate_items_get_commit_sha_0e67cdb1c7582ce3e2fd00367acc24db6242c6d6.json") }
    end
    let(:get_release_commit_response) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_1285b6df6fb756d8b31337be9dabbf3ec5c0bbfe.json") }
    end
    let(:get_commit_no_items) do
      { body: File.read("#{File.dirname(__FILE__)}/../test_files/get_commit_sha_4ceaceb20e700b92197daf8904f5c4e226625d8a.json") }
    end

    let(:hashes_to_responses) do
      {
        'a72c0435ecf71248f311900475e881cc07ac2eaf' => get_feat_commit_response,
        '0e67cdb1c7582ce3e2fd00367acc24db6242c6d6' => get_fix_commit_response,
        '1625e195a117ad0435864dc8a561e6a0c6052bdf' => get_paywalls_commit_response,
        '9a289e554fe384e6987b086fad047671058cf044' => get_perf_commit_response,
        'cfdd80f73d8c91121313d72227b4cbe283b57c1e' => get_next_release_commit_response,
        '819dc620db5608fb952c852038a3560554161707' => get_ci_commit_response,
        '7d77decbcc9098145d1efd4c2de078b6121c8906' => get_build_commit_response,
        '6d37c766b6da55dcab67c201c93ba3d4ca538e55' => get_refactor_commit_response,
        '1285b6df6fb756d8b31337be9dabbf3ec5c0bbfe' => get_release_commit_response,
        '4ceaceb20e700b92197daf8904f5c4e226625d8a' => get_commit_no_items
      }
    end

    describe '#latest_version_number' do
      let(:git_tag_output) do
        <<~GIT_TAG
          5.7.0
          5.7.1
          6.0.0-alpha.1
          6.0.0-alpha.2
          amazon-latest
          latest
        GIT_TAG
      end
      let(:git_tag_output_with_build_metadata) do
        <<~GIT_TAG
          5.7.0
          5.7.1
          6.0.0-alpha.1
          6.0.0-alpha.2
          6.0.0+3.2.1
          amazon-latest
          latest
        GIT_TAG
      end
      it 'finds latest version number' do
        stub_release_tags('', git_tag_output.split("\n"))

        latest_version = Fastlane::Helper::VersioningHelper.send(:latest_version_number)
        expect(latest_version).to eq("5.7.1")
      end

      it 'finds latest prerelease version number' do
        stub_release_tags('', git_tag_output.split("\n"))

        latest_version = Fastlane::Helper::VersioningHelper.send(:latest_version_number, include_prereleases: true)
        expect(latest_version).to eq("6.0.0-alpha.2")
      end

      it 'finds latest version number with build metadata' do
        stub_release_tags('', git_tag_output_with_build_metadata.split("\n"))

        latest_version = Fastlane::Helper::VersioningHelper.send(:latest_version_number, include_prereleases: false)
        expect(latest_version).to eq("6.0.0+3.2.1")
      end

      it 'finds latest version number from tags prefixed with the SDK folder' do
        stub_release_tags('cordova/', %w[cordova/5.7.0 cordova/5.7.1 cordova/6.0.0-alpha.1])

        latest_version = Fastlane::Helper::VersioningHelper.send(:latest_version_number)
        expect(latest_version).to eq("5.7.1")
      end
    end

    describe '#latest_version_number_smaller_than' do
      it 'finds latest version number smaller than the target from tags prefixed with the SDK folder' do
        stub_release_tags('cordova/', %w[cordova/5.7.0 cordova/5.7.1 cordova/5.8.0])

        latest_version = Fastlane::Helper::VersioningHelper.send(:latest_version_number_smaller_than, '5.8.0')
        expect(latest_version).to eq("5.7.1")
      end
    end

    it 'determines next version from the SDK folder commits since its release tag' do
      setup_commit_search_stubs(hashes_to_responses)
      stub_release_tags('cordova/', %w[cordova/1.10.1 cordova/1.11.0])
      stub_project_folder_commits('cordova/1.11.0', get_commits_response_patch)
      expect(Fastlane::Actions::GithubApiAction).not_to receive(:run).with(hash_including(path: %r{/compare/}))
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.11.1")
      expect(type_of_bump).to eq(:patch)
    end

    it 'determines next version from the PRs that commits mirrored into the monorepo come from' do
      stub_release_tags('cordova/', %w[cordova/1.11.0])
      stub_mirrored_commits('cordova/1.11.0', [
                              mirrored_commit('feat: add a thing (RevenueCat/cordova-plugin-purchases_internal#40)', 'Jane Doe', '1111111111111111111111111111111111111111')
                            ])
      stub_mirrored_pr(40, 'feat: add a thing', 'janedoe', 'pr:feat', '1111111111111111111111111111111111111111')

      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels('purchases', 'mock-github-token', 0, false, nil)

      expect(next_version).to eq("1.12.0")
      expect(type_of_bump).to eq(:minor)
    end

    it 'determines next version as patch correctly' do
      setup_commit_search_stubs(hashes_to_responses)
      mock_commits_since_last_release('6d37c766b6da55dcab67c201c93ba3d4ca538e55', get_commits_response_patch)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.11.1")
      expect(type_of_bump).to eq(:patch)
    end

    it 'determines next version as patch if labeled as force_patch' do
      # Every PR is labeled with both pr:other and pr:force_patch. Just pr:other would lead to this bump being skipped,
      # but the force_patch label should take precedence.
      hashes_to_responses.each_key do |key|
        hashes_to_responses[key] = get_patch_label_commit_response
      end
      setup_commit_search_stubs(hashes_to_responses)
      mock_commits_since_last_release('6d37c766b6da55dcab67c201c93ba3d4ca538e55', get_commits_response_patch)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.11.1")
      expect(type_of_bump).to eq(:patch)
    end

    it 'determines next version as patch if labeled as force_patch if current version is provided' do
      # Every PR is labeled with both pr:other and pr:force_patch. Just pr:other would lead to this bump being skipped,
      # but the force_patch label should take precedence.
      hashes_to_responses.each_key do |key|
        hashes_to_responses[key] = get_patch_label_commit_response
      end
      setup_commit_search_stubs(hashes_to_responses)
      mock_commits_since_last_release('6d37c766b6da55dcab67c201c93ba3d4ca538e55', get_commits_response_patch)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        '1.11.0-SNAPSHOT'
      )
      expect(next_version).to eq("1.11.1")
      expect(type_of_bump).to eq(:patch)
    end

    it 'skips version bump if only labeled as changelog_ignore' do
      # Every PR is labeled with pr:changelog_ignore. This should skip the version bump
      # and also be skipped in the changelog
      hashes_to_responses.each_key do |key|
        hashes_to_responses[key] = get_changelog_ignore_label_commit_response
      end
      setup_commit_search_stubs(hashes_to_responses)
      mock_commits_since_last_release('6d37c766b6da55dcab67c201c93ba3d4ca538e55', get_commits_response_patch)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.11.0")
      expect(type_of_bump).to eq(:skip)
    end

    it 'determines next version as patch if labeled as both changelog_ignore and fix' do
      # Every PR is labeled with both pr:changelog_ignore and pr:fix.
      # This should result in a patch bump (pr:fix takes precedence) but be skipped in the changelog
      hashes_to_responses.each_key do |key|
        hashes_to_responses[key] = get_changelog_ignore_and_fix_label_commit_response
      end
      setup_commit_search_stubs(hashes_to_responses)
      mock_commits_since_last_release('6d37c766b6da55dcab67c201c93ba3d4ca538e55', get_commits_response_patch)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.11.1")
      expect(type_of_bump).to eq(:patch)
    end

    it 'skips version bump if labeled as both changelog_ignore and other' do
      # Every PR is labeled with both pr:changelog_ignore and pr:other.
      # Since pr:changelog_ignore is filtered out, only pr:other remains which results in a skip
      hashes_to_responses.each_key do |key|
        hashes_to_responses[key] = get_changelog_ignore_and_other_label_commit_response
      end
      setup_commit_search_stubs(hashes_to_responses)
      mock_commits_since_last_release('6d37c766b6da55dcab67c201c93ba3d4ca538e55', get_commits_response_patch)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.11.0")
      expect(type_of_bump).to eq(:skip)
    end

    it 'skips version bump if only labeled as dependencies' do
      # Renovate PRs inherit pr:dependencies from the shared preset. On their own they should
      # not trigger a release; only native SDK bumps (which also carry pr:force_patch/pr:force_minor) do.
      hashes_to_responses.each_key do |key|
        hashes_to_responses[key] = get_dependencies_label_commit_response
      end
      setup_commit_search_stubs(hashes_to_responses)
      mock_commits_since_last_release('6d37c766b6da55dcab67c201c93ba3d4ca538e55', get_commits_response_patch)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.11.0")
      expect(type_of_bump).to eq(:skip)
    end

    it 'determines next version as patch if labeled as both dependencies and force_patch' do
      # Native dependency bumps carry both pr:dependencies (for changelog categorization) and
      # pr:force_patch, which is what actually forces the patch release.
      hashes_to_responses.each_key do |key|
        hashes_to_responses[key] = get_dependencies_and_force_patch_label_commit_response
      end
      setup_commit_search_stubs(hashes_to_responses)
      mock_commits_since_last_release('6d37c766b6da55dcab67c201c93ba3d4ca538e55', get_commits_response_patch)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.11.1")
      expect(type_of_bump).to eq(:patch)
    end

    it 'skips next version if no release is needed' do
      setup_commit_search_stubs(hashes_to_responses)
      mock_commits_since_last_release('1285b6df6fb756d8b31337be9dabbf3ec5c0bbfe', get_commits_response_skip)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.11.0")
      expect(type_of_bump).to eq(:skip)
    end

    it 'determines next version as minor correctly' do
      setup_commit_search_stubs(hashes_to_responses)

      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.12.0")
      expect(type_of_bump).to eq(:minor)
    end

    it 'determine next version as minor if labeled as force_minor' do
      # Every PR is labeled with both pr:phc_dependencies and pr:force_minor. Just pr:phc_dependencies would lead to
      # a patch bump, but the force_minor label should take precedence.
      hashes_to_responses.each_key do |key|
        hashes_to_responses[key] = get_minor_label_commit_response
      end
      setup_commit_search_stubs(hashes_to_responses)

      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:a72c0435ecf71248f311900475e881cc07ac2eaf',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(get_minor_label_commit_response)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.12.0")
      expect(type_of_bump).to eq(:minor)
    end

    it 'determine next version as minor if labeled as force_minor if current version is provided' do
      hashes_to_responses.each_key do |key|
        hashes_to_responses[key] = get_minor_label_commit_response
      end
      setup_commit_search_stubs(hashes_to_responses)

      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:a72c0435ecf71248f311900475e881cc07ac2eaf',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(get_minor_label_commit_response)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        '1.12.0-SNAPSHOT'
      )
      expect(next_version).to eq("1.12.0")
      expect(type_of_bump).to eq(:minor)
    end

    it 'determines next version as major correctly' do
      setup_commit_search_stubs(hashes_to_responses)

      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:a72c0435ecf71248f311900475e881cc07ac2eaf',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(get_breaking_commit_response)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("2.0.0")
      expect(type_of_bump).to eq(:major)
    end

    it 'determines next version as major correctly when current version is provided' do
      setup_commit_search_stubs(hashes_to_responses)

      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:a72c0435ecf71248f311900475e881cc07ac2eaf',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(get_breaking_commit_response)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        '1.12.0-SNAPSHOT'
      )
      expect(next_version).to eq("2.0.0")
      expect(type_of_bump).to eq(:major)
    end

    it 'determine next version throws error for major when current version is from a previous major' do
      v2_tags = ['2.0.0', '2.1.0', '2.1.1']
      setup_commit_search_stubs(hashes_to_responses, tags: all_existing_tags + v2_tags)

      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:a72c0435ecf71248f311900475e881cc07ac2eaf',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(get_breaking_commit_response)
      expect_any_instance_of(Object).not_to receive(:sleep)

      expect do
        Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          '1.12.0-SNAPSHOT'
        )
      end.to raise_exception(StandardError)
    end

    it 'sleeps between getting commits info if passing rate limit sleep' do
      setup_commit_search_stubs(hashes_to_responses)

      expect_any_instance_of(Object).to receive(:sleep).with(3).exactly(10).times
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        3,
        false,
        nil
      )
      expect(next_version).to eq("1.12.0")
      expect(type_of_bump).to eq(:minor)
    end

    it 'fails if it finds multiple commits with same sha and disambiguation does not narrow it down' do
      setup_commit_search_stubs(hashes_to_responses)

      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:0e67cdb1c7582ce3e2fd00367acc24db6242c6d6',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(get_duplicate_items_fix_commit_response)
      # See the analogous spec under `.auto_generate_changelog` for why the
      # `merge_commit_sha` returned here intentionally does not match.
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/repos/RevenueCat/mock-repo-name/pulls/1751',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return({ body: { 'merge_commit_sha' => 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef' }.to_json })

      expect do
        Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
          'mock-repo-name',
          'mock-github-token',
          0,
          false,
          nil
        )
      end.to raise_exception(StandardError, /Multiple PRs \(#1751, #1751\) match commit 0e67cdb1c7582ce3e2fd00367acc24db6242c6d6/)
    end

    it 'skips if it finds commit without a pr associated' do
      setup_commit_search_stubs(hashes_to_responses)
      mock_commits_since_last_release('4ceaceb20e700b92197daf8904f5c4e226625d8a', get_commits_response_no_pr)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("1.11.0")
      expect(type_of_bump).to eq(:skip)
    end

    it 'ignores commits without associated prs' do
      setup_commit_search_stubs(hashes_to_responses)

      mock_commits_since_last_release('885cfa2d3d570c7427ad6581bc8e4e6c4baf82e4', get_commits_response_no_pr_more_commits)
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: '/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:a72c0435ecf71248f311900475e881cc07ac2eaf',
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(get_breaking_commit_response)
      expect_any_instance_of(Object).not_to receive(:sleep)
      next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
        'mock-repo-name',
        'mock-github-token',
        0,
        false,
        nil
      )
      expect(next_version).to eq("2.0.0")
      expect(type_of_bump).to eq(:major)
    end

    context 'with fallback_pr_lookup opt-in' do
      let(:fake_sha) { 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef' }
      let(:empty_search_response) { { body: JSON.generate('items' => []) } }
      let(:commits_with_pr_ref_response) do
        {
          body: JSON.generate(
            'commits' => [
              {
                'sha' => fake_sha,
                'commit' => {
                  'author' => { 'name' => 'Antonio Pallares' },
                  'message' => "Fix flaky race condition (#42)"
                }
              }
            ]
          )
        }
      end
      let(:patch_pr_response) do
        {
          body: JSON.generate(
            'number' => 42,
            'title' => 'Fix flaky race condition',
            'user' => { 'login' => 'pallares' },
            'labels' => [{ 'name' => 'pr:fix' }],
            'merged_at' => '2026-04-22T12:00:00Z',
            'merge_commit_sha' => fake_sha,
            'base' => { 'ref' => 'main' }
          )
        }
      end

      before do
        setup_tag_stubs
        mock_commits_since_last_release(fake_sha, commits_with_pr_ref_response)
        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: "/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:#{fake_sha}",
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return(empty_search_response)
      end

      it 'falls back to direct PR lookup and uses PR labels to determine the bump when enabled' do
        expect(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: "/repos/RevenueCat/mock-repo-name/pulls/42",
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return(patch_pr_response)
          .once

        next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
          'mock-repo-name', 'mock-github-token', 0, false, nil,
          fallback_pr_lookup: true
        )
        expect(type_of_bump).to eq(:patch)
        expect(next_version).to eq("1.11.1")
      end

      it 'does not hit the direct PR endpoint when disabled and stays at :skip' do
        expect(Fastlane::Actions::GithubApiAction).not_to receive(:run)
          .with(hash_including(path: %r{/pulls/\d+\z}))

        next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
          'mock-repo-name', 'mock-github-token', 0, false, nil
        )
        expect(type_of_bump).to eq(:skip)
        expect(next_version).to eq("1.11.0")
      end
    end

    context 'when a commit came from a stacked PR' do
      let(:stacked_sha) { 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef' }
      let(:commits_response) do
        {
          body: JSON.generate(
            'commits' => [
              {
                'sha' => stacked_sha,
                'commit' => {
                  'author' => { 'name' => 'Antonio Pallares' },
                  'message' => 'Add maestro E2E test for purchase through paywall (#837)'
                }
              }
            ]
          )
        }
      end

      before do
        setup_tag_stubs
        mock_commits_since_last_release(stacked_sha, commits_response)
        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: "/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:#{stacked_sha}",
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return({ body: JSON.generate('items' => []) })
      end

      it 'uses the PR labels to determine the bump, without opting in' do
        allow(Fastlane::Actions::GithubApiAction).to receive(:run)
          .with(hash_including(server_url: server_url,
                               path: "/repos/RevenueCat/mock-repo-name/commits/#{stacked_sha}/pulls",
                               http_method: http_method,
                               body: {},
                               api_token: 'mock-github-token'))
          .and_return({
                        body: JSON.generate(
                          [{
                            'number' => 837,
                            'title' => 'Add maestro E2E test for purchase through paywall',
                            'user' => { 'login' => 'ajpallares' },
                            'labels' => [{ 'name' => 'pr:feat' }],
                            'merged_at' => '2026-07-31T11:28:16Z',
                            'merge_commit_sha' => stacked_sha,
                            'base' => { 'ref' => 'e2e-tests-app' }
                          }]
                        )
                      })

        next_version, type_of_bump = Fastlane::Helper::VersioningHelper.determine_next_version_using_labels(
          'mock-repo-name', 'mock-github-token', 0, false, nil
        )
        expect(type_of_bump).to eq(:minor)
        expect(next_version).to eq("1.12.0")
      end
    end
  end

  describe '.increase_version' do
    it 'increases patch version number' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3', :patch, false)
      expect(next_version).to eq('1.2.4')
    end

    it 'increases minor version number' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3', :minor, false)
      expect(next_version).to eq('1.3.0')
    end

    it 'increases major version number' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3', :major, false)
      expect(next_version).to eq('2.0.0')
    end

    it 'increases minor snapshot version number' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3', :minor, true)
      expect(next_version).to eq('1.3.0-SNAPSHOT')
    end

    it 'increases major snapshot version number' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3', :major, true)
      expect(next_version).to eq('2.0.0-SNAPSHOT')
    end

    it 'increasing patch version number ignores build metadata' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3+3.2.1', :patch, false)
      expect(next_version).to eq('1.2.4')
    end

    it 'increasing minor version number ignores build metadata' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3+3.2.1', :minor, false)
      expect(next_version).to eq('1.3.0')
    end

    it 'increasing major version number ignores build metadata' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3+3.2.1', :major, false)
      expect(next_version).to eq('2.0.0')
    end

    it 'increasing minor snapshot version number ignores build metadata' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3+3.2.1', :minor, true)
      expect(next_version).to eq('1.3.0-SNAPSHOT')
    end

    it 'increasing major snapshot version number ignores build metadata' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3+3.2.1', :major, true)
      expect(next_version).to eq('2.0.0-SNAPSHOT')
    end

    it 'keeps version with snapshot but removing alpha modifier if it appears' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3-alpha.1', :major, true)
      expect(next_version).to eq('1.2.3-SNAPSHOT')
    end

    it 'keeps version with snapshot but removing beta modifier if it appears' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3-beta.1', :minor, true)
      expect(next_version).to eq('1.2.3-SNAPSHOT')
    end

    it 'keeps version with snapshot but removing rc modifier if it appears' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3-beta.1', :patch, true)
      expect(next_version).to eq('1.2.3-SNAPSHOT')
    end

    it 'keeps version but removing rc modifier if it appears' do
      next_version = Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3-beta.1', :patch, false)
      expect(next_version).to eq('1.2.3')
    end

    it 'fails if given snapshot version to bump' do
      expect do
        Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3-SNAPSHOT', :patch, false)
      end.to raise_exception(StandardError)
    end

    it 'fails if given unsupported version to bump' do
      expect do
        Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3-alpha', :patch, false)
      end.to raise_exception(StandardError)
    end

    it 'fails if given version with both prerelease modifier and build metadata to bump' do
      expect do
        Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3-rc.1+2.3.1', :patch, false)
      end.to raise_exception(StandardError)
    end

    it 'fails if given version with incorrect build metadata to bump' do
      expect do
        Fastlane::Helper::VersioningHelper.calculate_next_version('1.2.3+meta data', :patch, false)
      end.to raise_exception(StandardError)
    end
  end

  describe '.detect_bump_type' do
    it 'correctly detects patch bumps' do
      bump_type = Fastlane::Helper::VersioningHelper.detect_bump_type('1.2.3', '1.2.4')
      expect(bump_type).to eq(:patch)
    end

    it 'correctly detects minor bumps' do
      bump_type = Fastlane::Helper::VersioningHelper.detect_bump_type('1.2.3', '1.3.0')
      expect(bump_type).to eq(:minor)
    end

    it 'correctly detects major bumps' do
      bump_type = Fastlane::Helper::VersioningHelper.detect_bump_type('1.2.3', '2.0.0')
      expect(bump_type).to eq(:major)
    end

    it 'correctly detects no version bump' do
      bump_type = Fastlane::Helper::VersioningHelper.detect_bump_type('1.2.3', '1.2.3')
      expect(bump_type).to eq(:none)
    end

    it 'fails if incompatible versions' do
      expect(FastlaneCore::UI).to receive(:error)
        .with("Can't detect bump type because version 1.2.3 and 1.2 have a different format")
        .once
      bump_type = Fastlane::Helper::VersioningHelper.detect_bump_type('1.2.3', '1.2')
      expect(bump_type).to eq(:none)
    end

    it 'fails if versions don\'t have 3 segments' do
      expect(FastlaneCore::UI).to receive(:error)
        .with("Can't detect bump type because versions don't follow format x.y.z")
        .once
      bump_type = Fastlane::Helper::VersioningHelper.detect_bump_type('1.3', '1.2')
      expect(bump_type).to eq(:none)
    end
  end

  describe 'append_phc_version_if_necessary' do
    params_set = [
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: false,
        hybrid_common_version: "12.0.0",
        new_version_number: "2.0.0",
        expected_version: "2.0.0"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: nil,
        hybrid_common_version: "12.0.0",
        new_version_number: "2.0.0",
        expected_version: "2.0.0"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: true,
        include_prereleases: false,
        hybrid_common_version: "12.0.0",
        new_version_number: "2.0.0",
        expected_version: "2.0.0+12.0.0"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: false,
        include_prereleases: false,
        hybrid_common_version: "12.0.0",
        new_version_number: "2.0.0",
        expected_version: "2.0.0"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: true,
        hybrid_common_version: "12.0.0",
        new_version_number: "2.0.0",
        expected_version: "2.0.0"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: false,
        hybrid_common_version: " ",
        new_version_number: "2.0.0",
        expected_version: "2.0.0"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: false,
        hybrid_common_version: nil,
        new_version_number: "2.0.0",
        expected_version: "2.0.0"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: false,
        hybrid_common_version: "12.0.0",
        new_version_number: " ",
        expected_version: " "
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: false,
        hybrid_common_version: "12.0.0",
        new_version_number: nil,
        expected_version: nil
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: false,
        hybrid_common_version: "12.0.0",
        new_version_number: "2.0.0-SNAPSHOT",
        expected_version: "2.0.0-SNAPSHOT"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: false,
        hybrid_common_version: "12.0.0",
        new_version_number: "2.0.0-alpha.1",
        expected_version: "2.0.0-alpha.1"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: false,
        hybrid_common_version: "12.0.0",
        new_version_number: "2.0.0-beta.1",
        expected_version: "2.0.0-beta.1"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: false,
        hybrid_common_version: "12.0.0",
        new_version_number: "2.0.0+meta",
        expected_version: "2.0.0+meta"
      ),
      AppendPhcVersionIfNecessaryParams.new(
        append_phc_version_if_next_version_is_not_prerelease: nil,
        include_prereleases: false,
        hybrid_common_version: "12.0.0",
        new_version_number: "2.0.0+",
        expected_version: "2.0.0+"
      )
    ]

    params_set.each_with_index do |params, i|
      it "#{i} - params: #{params}" do
        actual_version = Fastlane::Helper::VersioningHelper.append_phc_version_if_necessary(
          params.append_phc_version_if_next_version_is_not_prerelease,
          params.include_prereleases,
          params.hybrid_common_version,
          params.new_version_number
        )

        expect(actual_version).to eq(params.expected_version)
      end
    end
  end

  def setup_tag_stubs(tags: all_existing_tags)
    allow(Fastlane::Actions).to receive(:sh).with('git fetch --tags -f')
    stub_release_tags('', tags)
  end

  def stub_release_tags(prefix, tags)
    allow(Fastlane::Actions).to receive(:sh)
      .with('git', '-C', anything, 'rev-parse', '--show-prefix', log: false)
      .and_return("#{prefix}\n")
    allow(Fastlane::Actions).to receive(:sh)
      .with('git', 'tag', '--list', "#{prefix}*", log: false)
      .and_return(tags.join("\n"))
  end

  def stub_project_folder_commits(tag, commits_response)
    git_log_output = JSON.parse(commits_response[:body])['commits'].reverse.map do |commit|
      "#{commit['sha']}\x1f#{commit['commit']['author']['name']}\x1f#{commit['commit']['message']}\n\x1e\n"
    end
    allow(Fastlane::Actions).to receive(:sh)
      .with('git', '-C', anything, 'rev-parse', '--is-shallow-repository', log: false)
      .and_return("false\n")
    allow(Fastlane::Actions).to receive(:sh)
      .with('git', '-C', anything, 'merge-base', tag, 'HEAD', log: false, error_callback: anything)
      .and_return("cfdd80f73d8c91121313d72227b4cbe283b57c1e\n")
    allow(Fastlane::Actions).to receive(:sh)
      .with('git', '-C', anything, 'log', '--format=%H%x1f%an%x1f%B%x1e', "#{tag}..HEAD", '--', '.', log: false)
      .and_return(git_log_output.join)
  end

  def mirrored_commit(subject, author_name, origin_sha)
    { 'sha' => origin_sha.tr('12', 'ab'), 'commit' => { 'author' => { 'name' => author_name }, 'message' => "#{subject}\n\nGitOrigin-RevId: #{origin_sha}" } }
  end

  def stub_mirrored_commits(tag, commits)
    allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:project_folder_commits_since_tag).with(tag).and_return(commits)
  end

  def stub_mirrored_pr(number, title, login, label, merge_commit_sha)
    allow(Fastlane::Actions::GithubApiAction).to receive(:run)
      .with(hash_including(path: "/repos/RevenueCat/cordova-plugin-purchases_internal/pulls/#{number}"))
      .and_return(body: { 'number' => number, 'title' => title, 'user' => { 'login' => login }, 'labels' => [{ 'name' => label }],
                          'merged_at' => '2026-11-30T10:00:00Z', 'merge_commit_sha' => merge_commit_sha, 'base' => { 'ref' => 'main' } }.to_json)
  end

  def setup_commit_search_stubs(hashes_to_responses,
                                commits_response = get_commits_response,
                                last_release_sha = 'cfdd80f73d8c91121313d72227b4cbe283b57c1e',
                                tags: ['0.1.0', '0.1.1', '1.11.0', '1.1.1.1', '1.1.1-alpha.1', '1.10.1'])
    setup_tag_stubs(tags: tags)
    mock_commits_since_last_release(last_release_sha, commits_response)
    hashes_to_responses.each do |hash, response|
      allow(Fastlane::Actions::GithubApiAction).to receive(:run)
        .with(hash_including(server_url: server_url,
                             path: "/search/issues?q=repo:RevenueCat/mock-repo-name+is:pr+base:main+SHA:#{hash}",
                             http_method: http_method,
                             body: {},
                             api_token: 'mock-github-token'))
        .and_return(response)
    end
  end

  def mock_commits_since_last_release(last_commit_hash, response)
    allow(Fastlane::Actions::LastGitCommitAction).to receive(:run)
      .and_return(commit_hash: last_commit_hash)
    allow(Fastlane::Actions::GithubApiAction).to receive(:run)
      .with(hash_including(server_url: server_url,
                           path: "/repos/RevenueCat/mock-repo-name/compare/1.11.0...#{last_commit_hash}",
                           http_method: http_method,
                           body: {},
                           api_token: 'mock-github-token'))
      .and_return(response)
  end
end
