describe Fastlane::Actions::CreateReleaseTagAction do
  describe '#run' do
    let(:other_action) { double('other_action') }

    before do
      allow(described_class).to receive(:other_action).and_return(other_action)
    end

    def stub_tag_exists(tag, exists)
      allow(other_action).to receive(:git_tag_exists).with(tag: tag, remote: true, remote_name: 'origin').and_return(exists)
    end

    it 'creates and pushes the version as the tag in a repo that holds a single SDK' do
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('')
      stub_tag_exists('9.0.6', false)
      expect(other_action).to receive(:add_git_tag).with(tag: '9.0.6').once
      expect(other_action).to receive(:push_git_tags).with(tag: '9.0.6').once

      expect(described_class.run(version: '9.0.6')).to eq('9.0.6')
    end

    it "creates and pushes the version prefixed with the SDK's folder in the SDK monorepo" do
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('cordova/')
      stub_tag_exists('cordova/9.0.6', false)
      expect(other_action).to receive(:add_git_tag).with(tag: 'cordova/9.0.6').once
      expect(other_action).to receive(:push_git_tags).with(tag: 'cordova/9.0.6').once

      expect(described_class.run(version: '9.0.6')).to eq('cordova/9.0.6')
    end

    it 'fails without tagging when the tag already exists on origin' do
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('cordova/')
      stub_tag_exists('cordova/9.0.6', true)
      expect(other_action).not_to receive(:add_git_tag)
      expect(other_action).not_to receive(:push_git_tags)

      expect { described_class.run(version: '9.0.6') }
        .to raise_error(FastlaneCore::Interface::FastlaneError, 'git tag cordova/9.0.6 already exists!')
    end
  end

  describe '#available_options' do
    it 'requires the version' do
      version_option = described_class.available_options.find { |option| option.key == :version }

      expect(version_option.optional).to be(false)
    end
  end
end
