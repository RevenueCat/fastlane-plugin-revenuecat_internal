describe Fastlane::Actions::CurrentRepoNameAction do
  describe '#run' do
    def stub_origin_url(url)
      allow(Fastlane::Actions).to receive(:sh)
        .with('git', 'remote', 'get-url', 'origin', log: false, error_callback: anything)
        .and_return("#{url}\n")
    end

    {
      'https://github.com/RevenueCat/purchases-ios_internal' => 'purchases-ios_internal',
      'https://github.com/RevenueCat/purchases.git' => 'purchases',
      'git@github.com:RevenueCat/purchases.git' => 'purchases',
      'ssh://git@github.com/RevenueCat/cordova-plugin-purchases_internal.git' => 'cordova-plugin-purchases_internal',
      'https://github.com/revenuecat/purchases-android_internal/' => 'purchases-android_internal',
      'https://x-access-token:secret-token@github.com/RevenueCat/purchases.git' => 'purchases'
    }.each do |url, repo_name|
      it "returns #{repo_name} for #{url}" do
        stub_origin_url(url)

        expect(described_class.run({})).to eq(repo_name)
      end
    end

    it 'fails without printing the URL when origin is not a RevenueCat repo' do
      stub_origin_url('https://x-access-token:secret-token@github.com/someone/purchases.git')

      expect { described_class.run({}) }
        .to raise_error(FastlaneCore::Interface::FastlaneError, "The origin remote isn't a RevenueCat repo on GitHub.")
    end

    it 'fails when there is no origin remote' do
      allow(Fastlane::Actions).to receive(:sh) do |*_args, error_callback:, **_options|
        error_callback.call("error: No such remote 'origin'")
      end

      expect { described_class.run({}) }
        .to raise_error(FastlaneCore::Interface::FastlaneError, 'Cannot read the origin remote to tell which RevenueCat repo this is.')
    end
  end

  describe '#available_options' do
    it 'has no options' do
      expect(described_class.available_options.size).to eq(0)
    end
  end
end
