describe Fastlane::Actions::StageAndUploadSnapshotsToSentryAction do
  describe '.run' do
    it 'stages snapshots and uploads them with CI metadata' do
      snapshots = [{ path: '/tmp/image.png', relative_path: 'group/image.png', metadata: { display_name: 'Image' } }]
      metadata = { org_slug: 'revenuecat', project_slug: 'purchases-ios', force_git_metadata: true }
      other_action = double('other_action')

      allow(described_class).to receive(:other_action).and_return(other_action)
      allow(Fastlane::Actions).to receive(:git_branch).and_return('feature')
      expect(Fastlane::Helper::SentrySnapshotsHelper).to receive(:with_staged_snapshots).with(snapshots).and_yield('/tmp/staged')
      expect(other_action).to receive(:sentry_ci_metadata)
        .with(org_slug: 'revenuecat', project_slug: 'purchases-ios')
        .and_return(metadata)
      expect(other_action).to receive(:sentry_upload_snapshots).with({
        org_slug: 'revenuecat',
        project_slug: 'purchases-ios',
        force_git_metadata: true,
        path: '/tmp/staged',
        app_id: 'com.revenuecat.PaywallsTester'
      })

      described_class.run(
        snapshots: snapshots,
        app_id: 'com.revenuecat.PaywallsTester',
        org_slug: 'revenuecat',
        project_slug: 'purchases-ios'
      )
    end

    it 'protects the main baseline and forwards the explicit override' do
      snapshots = [{ path: '/tmp/image.png', relative_path: 'image.png', metadata: {} }]
      other_action = double('other_action')
      sentry_helper = class_double('Fastlane::Helper::SentryHelper')

      stub_const('Fastlane::Helper::SentryHelper', sentry_helper)
      allow(described_class).to receive(:other_action).and_return(other_action)
      allow(Fastlane::Actions).to receive(:git_branch).and_return('main')
      allow(other_action).to receive(:sentry_ci_metadata).and_return({ force_git_metadata: true })
      allow(other_action).to receive(:sentry_upload_snapshots)
      allow(Fastlane::Helper::SentrySnapshotsHelper).to receive(:with_staged_snapshots).and_yield('/tmp/staged')
      expect(sentry_helper).to receive(:find_and_check_sentry_cli_path!).with({}).and_return('/fake/sentry-cli')
      expect(Fastlane::Helper::SentrySnapshotsHelper).to receive(:ensure_no_partial_run!).with(
        '/tmp/staged',
        'com.revenuecat.PaywallsTester',
        '/fake/sentry-cli',
        'main',
        override: true
      )

      described_class.run(
        snapshots: snapshots,
        app_id: 'com.revenuecat.PaywallsTester',
        org_slug: 'revenuecat',
        project_slug: 'purchases-ios',
        main_branch: 'main',
        snapshot_count_override: true
      )
    end
  end

  describe '.available_options' do
    it 'requires snapshots and Sentry destination details' do
      expect(described_class.available_options.map(&:key))
        .to eq(%i[snapshots app_id org_slug project_slug main_branch snapshot_count_override])
    end

    it 'converts a true environment override to a boolean' do
      ENV['SNAPSHOT_COUNT_OVERRIDE'] = 'true'

      configuration = FastlaneCore::Configuration.create(described_class.available_options, {})

      expect(configuration[:snapshot_count_override]).to be(true)
    ensure
      ENV.delete('SNAPSHOT_COUNT_OVERRIDE')
    end

    it 'converts a false environment override to a boolean' do
      ENV['SNAPSHOT_COUNT_OVERRIDE'] = 'false'

      configuration = FastlaneCore::Configuration.create(described_class.available_options, {})

      expect(configuration[:snapshot_count_override]).to be(false)
    ensure
      ENV.delete('SNAPSHOT_COUNT_OVERRIDE')
    end
  end
end
