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

  describe '.project_folder_commits_since_tag' do
    def stub_history(shallow:, merge_base_found:)
      allow(Fastlane::Actions).to receive(:sh)
        .with('git', '-C', '/repo/cordova', 'rev-parse', '--is-shallow-repository', log: false)
        .and_return("#{shallow}\n")
      allow(Fastlane::Actions).to receive(:sh)
        .with('git', '-C', '/repo/cordova', 'merge-base', 'cordova/1.0.0', 'HEAD', log: false, error_callback: anything) do |*_args, **options|
          merge_base_found ? "aaa\n" : options[:error_callback].call('')
        end
    end

    before do
      stub_history(shallow: false, merge_base_found: true)
    end

    it 'fails in a shallow clone' do
      stub_history(shallow: true, merge_base_found: true)

      expect { described_class.project_folder_commits_since_tag('cordova/1.0.0') }
        .to raise_error(FastlaneCore::Interface::FastlaneError, /shallow clone/)
    end

    it 'fails when the tag and HEAD have no common history' do
      stub_history(shallow: false, merge_base_found: false)

      expect { described_class.project_folder_commits_since_tag('cordova/1.0.0') }
        .to raise_error(FastlaneCore::Interface::FastlaneError, %r{Cannot find the history between cordova/1.0.0 and HEAD})
    end

    it 'returns the commits that touch the project folder since the tag, newest first' do
      allow(Fastlane::Actions).to receive(:sh)
        .with('git', '-C', '/repo/cordova', 'log', '--format=%H%x1f%an%x1f%B%x1e', 'cordova/1.0.0..HEAD', '--', '.', log: false)
        .and_return("bbb\x1fJane Doe\x1ffix: something (#2)\n\nDetails\n\x1e\naaa\x1fJohn Doe\x1ffeat: other (#1)\n\x1e\n")

      expect(described_class.project_folder_commits_since_tag('cordova/1.0.0')).to eq(
        [
          { 'sha' => 'bbb', 'commit' => { 'author' => { 'name' => 'Jane Doe' }, 'message' => "fix: something (#2)\n\nDetails" } },
          { 'sha' => 'aaa', 'commit' => { 'author' => { 'name' => 'John Doe' }, 'message' => 'feat: other (#1)' } }
        ]
      )
    end

    it 'returns no commits when nothing touched the project folder' do
      allow(Fastlane::Actions).to receive(:sh)
        .with('git', '-C', '/repo/cordova', 'log', '--format=%H%x1f%an%x1f%B%x1e', 'cordova/1.0.0..HEAD', '--', '.', log: false)
        .and_return('')

      expect(described_class.project_folder_commits_since_tag('cordova/1.0.0')).to eq([])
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
