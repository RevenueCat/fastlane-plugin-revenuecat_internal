describe Fastlane::Helper::ReleaseTagsHelper do
  def stub_show_prefix(prefix, folder)
    allow(Fastlane::Actions).to receive(:sh)
      .with('git', '-C', folder, 'rev-parse', '--show-prefix', log: false)
      .and_return("#{prefix}\n")
  end

  before do
    allow(FastlaneCore::FastlaneFolder).to receive(:path).and_return('/repo/cordova/fastlane/')
  end

  describe '.tag_prefix' do
    it 'is empty when the project folder is the root of the repo' do
      stub_show_prefix('', '/repo/cordova')

      expect(described_class.tag_prefix).to eq('')
    end

    it 'is the path of the project folder inside the repo' do
      stub_show_prefix('cordova/', '/repo/cordova')

      expect(described_class.tag_prefix).to eq('cordova/')
    end

    it 'fails when there is no fastlane folder' do
      allow(FastlaneCore::FastlaneFolder).to receive(:path).and_return(nil)
      expect(Fastlane::Actions).not_to receive(:sh)

      expect { described_class.tag_prefix }.to raise_error(FastlaneCore::Interface::FastlaneError, /Cannot find the fastlane folder/)
    end
  end

  describe '.versions' do
    it 'returns all tags when there is no prefix' do
      stub_show_prefix('', '/repo/cordova')
      allow(Fastlane::Actions).to receive(:sh)
        .with('git', 'tag', '--list', '*', log: false)
        .and_return("1.0.0\n1.1.0-beta.1\nlatest\n")

      expect(described_class.versions).to eq(%w[1.0.0 1.1.0-beta.1 latest])
    end

    it 'returns the tags of the SDK folder without the prefix' do
      stub_show_prefix('cordova/', '/repo/cordova')
      allow(Fastlane::Actions).to receive(:sh)
        .with('git', 'tag', '--list', 'cordova/*', log: false)
        .and_return("cordova/1.0.0\ncordova/1.1.0-beta.1\n")

      expect(described_class.versions).to eq(%w[1.0.0 1.1.0-beta.1])
    end

    it 'returns no versions when there are no tags' do
      stub_show_prefix('cordova/', '/repo/cordova')
      allow(Fastlane::Actions).to receive(:sh)
        .with('git', 'tag', '--list', 'cordova/*', log: false)
        .and_return('')

      expect(described_class.versions).to eq([])
    end
  end

  describe '.tag_for_version' do
    it 'is the version when there is no prefix' do
      stub_show_prefix('', '/repo/cordova')

      expect(described_class.tag_for_version('1.0.0')).to eq('1.0.0')
    end

    it 'prefixes the version with the SDK folder' do
      stub_show_prefix('cordova/', '/repo/cordova')

      expect(described_class.tag_for_version('1.0.0')).to eq('cordova/1.0.0')
    end
  end
end
