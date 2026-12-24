# Changelog

## [0.11.2](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.11.1...v0.11.2) (2026-12-24)


### Fixed

* find PRs from the commit subject by default ([#217](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/217)) ([81fd96b](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/81fd96b459e6e418b2ceecc8c7ad6c12c0f0b850))
* look up a commit's PR without the search API when possible ([#215](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/215)) ([4f4c9cc](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/4f4c9cc3740447720562df53e3bb04cffddfa4b0))

## [0.11.1](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.11.0...v0.11.1) (2026-12-22)


### Fixed

* **sentry:** allow overriding SENTRY_BASE_SHA in merge queue builds ([#212](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/212)) ([24fe912](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/24fe912bd09ba3acedcaacddd8cc7e3552c382b3))
* **sentry:** honor SENTRY_BASE_SHA in merge queue builds ([24fe912](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/24fe912bd09ba3acedcaacddd8cc7e3552c382b3))

## [0.11.0](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.10.0...v0.11.0) (2026-12-21)


### Added

* comment the release on the PRs it includes ([#210](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/210)) ([9b390d4](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/9b390d42e22f8beebb6d1127b69ad7283b3c02c0))

## [0.10.0](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.9.1...v0.10.0) (2026-12-18)


### Added

* name snapshot bump PRs after the SDK folder ([#208](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/208)) ([b159ad4](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/b159ad4ed967ef489032e1bedfe8db55fba8ef36))

## [0.9.1](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.9.0...v0.9.1) (2026-12-16)


### Fixed

* **hotfix:** hotfix one SDK folder of a fix that changes several ([#204](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/204)) ([746b4d2](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/746b4d2b99e2ad805cdb7d5a58eb33493c4b1826))

## [0.9.0](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.8.0...v0.9.0) (2026-12-16)


### ⚠ BREAKING CHANGES

* require platform in slack_backend_integration_test_results ([#205](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/205))

### Added

* require platform in slack_backend_integration_test_results ([#205](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/205)) ([75a40ee](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/75a40ee3207196b47a016f174a11b5fdcb74ab47))

## [0.8.0](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.7.0...v0.8.0) (2026-12-14)


### Added

* credit contributors of imported public PRs in linked changelogs ([#198](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/198)) ([8947337](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/89473379df6651f55b2c68bee8f1697fd6112c40))


### Fixed

* **snapshots:** parse count override as boolean ([#203](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/203)) ([bef761b](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/bef761b7bef88830eb701b8ff630b23e70587616))

## [0.7.0](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.6.0...v0.7.0) (2026-12-14)


### Added

* **snapshots:** share Sentry snapshot upload action ([#200](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/200)) ([87c5243](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/87c5243a0cf6530f43c493b9cd6b7b5231da81e7))

## [0.6.0](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.5.0...v0.6.0) (2026-12-10)


### Added

* add public_repo_name to link public commits and PRs in changelogs ([#182](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/182)) ([54c597c](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/54c597c1c81a907bde1f8e65e5346820292dabf8))
* **merge_pr:** detect the merge queue of the base branch ([#196](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/196)) ([0da86a9](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/0da86a90167e04055b27ddf8d032aaf614bef78d))
* run the SDK folder's pipeline from trigger_action_in_circle_ci in the monorepo ([f9eb99a](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/f9eb99a60b3728e11cdba86434a22476bd1740de))
* trigger the SDK folder's own pipeline in the monorepo ([#193](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/193)) ([f9eb99a](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/f9eb99a60b3728e11cdba86434a22476bd1740de))


### Chores

* commit Gemfile.lock with gem checksums ([#199](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/199)) ([1ec99f3](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/1ec99f31fa5c35554f1616c9883ac094ec7fff15))

## [0.5.0](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.4.0...v0.5.0) (2026-12-04)


### Added

* **hotfix:** hotfix an SDK from its folder in the monorepo ([#194](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/194)) ([a736162](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/a73616243f5f718683022bf520b5fbcd21c0a750))

## [0.4.0](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.3.1...v0.4.0) (2026-12-02)


### Added

* add create_release_tag to tag releases with the SDK folder ([#192](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/192)) ([92e2b0d](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/92e2b0d218848f689a6403280967dc68f258f7da))
* add current_repo_name to read the repo name from the origin remote ([#189](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/189)) ([f6d60d9](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/f6d60d90d442baf377b8edbe0580d950b27eaa6c))
* attribute commits mirrored into the monorepo to their original PRs ([#187](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/187)) ([b7b7798](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/b7b7798eff12a78d99fb0dfcb1587b453eb5f458))
* name bump and changelog branches after the SDK folder ([#188](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/188)) ([b3f4678](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/b3f4678e23d894b62d823d34a6dc2109608ecf05))
* name release branches and PRs after the release tag ([#185](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/185)) ([0a6575c](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/0a6575c46d0de6ee6398aa68209945819f66ff12))
* read release tags prefixed with the SDK folder in the monorepo ([#183](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/183)) ([8b601fe](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/8b601fe1cd40925a6bc6d64b14b6aa4bd4228743))
* use only the SDK folder's commits for changelogs in the monorepo ([#184](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/184)) ([07670dc](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/07670dc150607971a7f3f23a31dd799c1a954601))

## [0.3.1](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.3.0...v0.3.1) (2026-11-23)


### Fixed

* stop silently skipping GitHub releases of Copybara-exported tags ([#180](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/180)) ([fa61c0c](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/fa61c0c68d53c957a48bd3ca6bbdeb070ae80b7b))

## [0.3.0](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.2.0...v0.3.0) (2026-11-20)


### Added

* **hotfix:** add omit_pr_references_in_changelog_files to create_hotfix ([#178](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/178)) ([e810927](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/e810927498e8fc6069717af4d6b3b76a293af3ca))

## [0.2.0](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/compare/v0.1.0...v0.2.0) (2026-11-18)


### Added

* add a callback before committing PHC version bumps ([#175](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/issues/175)) ([e685bda](https://github.com/RevenueCat/fastlane-plugin-revenuecat_internal/commit/e685bdaa96488e81b3eaf4e6ba5ae24f8b91e4a2))
