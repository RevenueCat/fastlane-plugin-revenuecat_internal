# revenuecat_internal plugin

[![fastlane Plugin Badge](https://rawcdn.githack.com/fastlane/fastlane/master/fastlane/assets/plugin-badge.svg)](https://rubygems.org/gems/fastlane-plugin-revenuecat_internal)

## Getting Started

This project is a [_fastlane_](https://github.com/fastlane/fastlane) plugin. To get started with `fastlane-plugin-revenuecat_internal`, add it to your project by running:

```bash
fastlane add_plugin revenuecat_internal
```

## About revenuecat_internal

A plugin including commonly used automation logic for RevenueCat SDKs.

### Actions

- `bump_version_update_changelog_create_pr`: This action asks for a new version number and updates all occurences of the old version number (passed as a parameter) in the list of files to update (also passed as a parameter). It also fetches the list of commits since the last tag in the given repo and generates a changelog using those, allowing the user to edit the result. Finally, it creates a release branch in the form of `release/NEW_VERSION_NUMBER`, commits and pushes all changes to `origin` and creates a release PR.
- `create_hotfix`: This action releases a fix on an older release. Given a PR merged into the default branch and the release to patch (`10.2.0`, or `10` for the latest `10.x.y`), it creates a `hotfix/<tag>` base branch at the tag, cherry-picks the fix onto `release/<next patch>`, bumps the version, writes the changelog from the PR and opens the release PR into the base branch. Rerunning it resumes where it stopped: after a cherry-pick conflict, resolve it, run `git cherry-pick --continue` and run the same command again. Run non-interactively, it aborts a conflict and comments the command to run locally on the PR. In the SDK monorepo, run it from the SDK's folder: tags and branches are prefixed with the folder (`cordova/10.2.0`, `release/cordova/10.2.1`), and it refuses a fix that changes files outside the folder.
- `replace_version_number`: This action asks for a new version number and updates all occurences of the old version number (passed as a parameter) in the list of files to update (also passed as a parameter).
- `create_next_snapshot_version`: This action bumps the version to the next minor with a `-SNAPSHOT` suffix and creates a PR with the changes. This action will be a no-op if the current version already is a `-SNAPSHOT`.
- `create_github_release`: This action will create a github release with the given version number as name and tag and the contents of the CHANGELOG.latest.md file as description. It can also upload files to the release if needed.
- `replace_text_in_files`: This action will replace all the occurences of the old text with new text in the list of given paths to files.
- `commit_current_changes`: This action will commit all currently modified files into the current branch in the local repository. (This will not include untracked files)
- `current_repo_name`: This action returns the name of the RevenueCat repo the `origin` remote points to, e.g. `purchases-ios_internal`, or `purchases` in the SDK monorepo. Pass it as `repo_name` so the same Fastfile works in both. It fails if `origin` is missing or isn't a RevenueCat repo on GitHub.
- `create_release_tag`: This action tags the current commit as the release of a version and pushes the tag to `origin`. The tag is the version itself (`5.7.0`) in a repo that holds a single SDK, or prefixed with the SDK's folder (`cordova/5.7.0`) in the SDK monorepo, so the same Fastfile works in both. It fails if the tag already exists on `origin`, or if there is no `fastlane` folder to tell which SDK is releasing.
- `get_latest_github_release_within_same_major`: This action will return the latest release found in github for the same major version as the one given as parameter.
- `get_latest_release_before_version`: This action returns the highest stable release of a RevenueCat repository, read from its GitHub releases, that is lower than the given version (e.g. `5.92.1` for `5.93.0-SNAPSHOT`). Useful to know which release a build of the current branch is an update from.
- `run_sdk_update_maestro_test`: This action runs a Maestro SDK update test on a booted iOS simulator or Android emulator. It takes a list of steps, each with an app built against some SDK version and a flow, and starts from a clean state. Each step backgrounds the app, installs its app over the previous one keeping its data, like an app update, and runs its flow. After backgrounding the app, only steps after the first wait three seconds for the background transition. The whole sequence is retried from a clean state on failure. To run several test cases, call it once per test case. On iOS, the clean state includes resetting the simulator's keychain. On Android, all APKs must be signed with the same key, e.g. by building them on the same machine.
- `update_hybrids_versions_file`: This action is meant for hybrid sdks only. It will update the `VERSIONS.md` file given with a new entry including the new version if the SDK and the iOS, Android and hybrid common sdk versions.
- `validate_version_not_in_maven_central`: This action checks if a specific version of Maven artifacts already exists in Maven Central before deployment. It prevents accidental re-releases by failing if any of the specified artifacts are already published.
- `generate_mobile_app_release_notes`: This action generates customer-facing release notes for the RevenueCat mobile app in the on-brand voice using the Claude CLI. It takes the list of changes and the target store (`ios` or `android`, which enforces Google Play's 500 character limit) and returns the generated notes as a String.
- `wait_for_pods_in_cocoapods_cdn`: This action waits until the given pod versions are available on the CocoaPods CDN. A pod pushed to trunk isn't immediately resolvable by `pod install`, so gate iOS CI jobs on this action to keep them from starting expensive work against a pod that hasn't propagated yet. Takes either an explicit `pods` hash or `podspec_paths` to read the pinned versions from.
- `wait_for_artifacts_in_maven_central`: This action waits until the given artifact versions can be resolved from Maven Central. A release published to the Central Portal isn't immediately served by Maven Central, so Gradle fails to find it until it syncs; gate anything that consumes a fresh release on this action.
- `ci_pull_request_context`: This action returns the current CircleCI pull-request number, head commit and branch and, for merge-queue builds, the target branch and actual base SHA encoded in the queue branch. CircleCI values take precedence over Git fallbacks. It returns an empty hash outside a pull request.
- `sentry_ci_metadata`: This action combines the Sentry organization and project with normalized CircleCI pull-request context. Sentry infers ordinary Git metadata; merge-queue builds provide their encoded base branch and SHA explicitly.
- `stage_and_upload_snapshots_to_sentry`: This action stages snapshot PNGs with either generated metadata or existing JSON sidecars, validates their relative paths, and uploads them through `fastlane-plugin-sentry` with normalized CI metadata.

### Linked SDK changelogs

Pass the public repository's name as `public_repo_name` to `bump_version_update_changelog_create_pr` and `create_hotfix`. Keep passing the internal repository's name as `repo_name`. The actions add links after changelog filtering. Version calculation continues to use the existing PR lookup. If `omit_pr_references_in_changelog_files` is also enabled, Fastlane logs a migration warning and generates linked changelogs.

Release prep looks for each source commit in the public default branch. A shared SHA takes precedence over Copybara's `GitOrigin-RevId`. Missing or ambiguous mappings and failed public history reads log warnings and leave the entries in place without public commit links. Hotfixes can link to the release snapshot by tag when an individual commit cannot be resolved.

An internal PR link requires a merged PR with the exact source SHA. Entries without a PR omit the bare PR suffix. `create_github_release` uses the existing `CHANGELOG.latest.md` as the release body.

### Linked SDK changelogs

Pass the public repository's name as `public_repo_name` to `bump_version_update_changelog_create_pr` and `create_hotfix`. Keep passing the internal repository's name as `repo_name`. The actions add links after changelog filtering. Version calculation continues to use the existing PR lookup. If `omit_pr_references_in_changelog_files` is also enabled, Fastlane logs a migration warning and generates linked changelogs.

Release prep looks for each source commit in the public default branch. A shared SHA takes precedence over Copybara's `GitOrigin-RevId`. Missing or ambiguous mappings and failed public history reads log warnings and leave the entries in place without public commit links. Hotfixes can link to the release snapshot by tag when an individual commit cannot be resolved.

An internal PR link requires a merged PR with the exact source SHA. Entries without a PR omit the bare PR suffix. PRs opened by the `import-public-pr` job of `sdks-circleci-orb` credit the contributor, the public PR, and the approver instead of the import bot. `create_github_release` uses the existing `CHANGELOG.latest.md` as the release body.

## Example

Check out the [example `Fastfile`](fastlane/Fastfile) to see how to use this plugin. Try it by cloning the repo, running `fastlane install_plugins` and `bundle exec fastlane test`.

## Run tests for this plugin

To run both the tests, and code style validation, run

```
bundle exec rake
```

To automatically fix many of the styling issues, use
```
rubocop -a
```

## Releasing

PR titles must follow [Conventional Commits](https://conventionalcommits.org/) (checked by the `PR title` workflow), since they become the squash-merge commit message.

[release-please](https://github.com/googleapis/release-please) keeps a release PR open that bumps `version.rb` and updates `CHANGELOG.md` from the merged commits. Merging it creates the `vX.Y.Z` tag and GitHub release.

`feat` releases a minor version; `fix`, `perf`, `revert`, `chore` and `docs` release a patch. `ci`, `build`, `refactor`, `test` and `style` do not trigger a release. A `!` after the type (e.g. `feat!:`) releases a minor version while on `0.x`, and a major version after that.

## Issues and Feedback

For any other issues and feedback about this plugin, please submit it to this repository.

## Troubleshooting

If you have trouble using plugins, check out the [Plugins Troubleshooting](https://docs.fastlane.tools/plugins/plugins-troubleshooting/) guide.

## Using _fastlane_ Plugins

For more information about how the `fastlane` plugin system works, check out the [Plugins documentation](https://docs.fastlane.tools/plugins/create-plugin/).

## About _fastlane_

_fastlane_ is the easiest way to automate beta deployments and releases for your iOS and Android apps. To learn more, check out [fastlane.tools](https://fastlane.tools).
