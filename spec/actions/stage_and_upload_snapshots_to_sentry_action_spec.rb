describe Fastlane::Actions::StageAndUploadSnapshotsToSentryAction do
  describe '.run' do
    it 'stages snapshots and uploads them with CI metadata' do
      snapshots = [{ path: '/tmp/image.png', relative_path: 'group/image.png', metadata: { display_name: 'Image' } }]
      metadata = { org_slug: 'revenuecat', project_slug: 'purchases-ios', force_git_metadata: true }
      other_action = double('other_action')

      allow(described_class).to receive(:other_action).and_return(other_action)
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
  end

  describe '.available_options' do
    it 'requires snapshots and Sentry destination details' do
      expect(described_class.available_options.map(&:key)).to eq(%i[snapshots app_id org_slug project_slug])
    end
  end
end
