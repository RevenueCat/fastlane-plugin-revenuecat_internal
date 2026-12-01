describe Fastlane::Actions::ReleaseTagForVersionAction do
  describe '#run' do
    it 'returns the version in a repo that holds a single SDK' do
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('')

      expect(described_class.run(version: '9.0.6')).to eq('9.0.6')
    end

    it "returns the version prefixed with the SDK's folder in the SDK monorepo" do
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('cordova/')

      expect(described_class.run(version: '9.0.6')).to eq('cordova/9.0.6')
    end
  end

  describe '#available_options' do
    it 'requires the version' do
      version_option = described_class.available_options.find { |option| option.key == :version }

      expect(version_option.optional).to be(false)
    end
  end
end
