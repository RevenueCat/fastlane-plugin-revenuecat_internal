describe Fastlane::Actions::TriggerActionInCircleCiAction do
  describe '#run' do
    let(:circle_token) { 'dummy_token' }
    let(:action) { 'deploy' }
    let(:repo_name) { 'example_repo' }
    let(:branch) { 'main' }
    let(:fake_url) { 'https://app.circleci.com/pipelines/github/RevenueCat/example_repo/1' }
    let(:headers) do
      {
        'Circle-Token' => circle_token,
        'Content-Type' => 'application/json',
        'Accept' => 'application/json'
      }
    end

    before do
      allow(Fastlane::UI).to receive(:important)
      allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('')
      stub_request(:post, "https://circleci.com/api/v2/project/github/RevenueCat/#{repo_name}/pipeline").
        with(
          body: hash_including(
            parameters: { 'action' => action },
            branch: branch
          ),
          headers: headers
        ).
        to_return(status: 201, body: { number: 1 }.to_json, headers: {})
    end

    it 'triggers a CircleCI pipeline and prints the workflow URL' do
      Fastlane::Actions::TriggerActionInCircleCiAction.run(
        circle_token: circle_token,
        action: action,
        repo_name: repo_name,
        branch: branch
      )

      expect(Fastlane::UI).to have_received(:important).with("Workflow: #{fake_url}")
    end

    it 'raises an error if the CIRCLE_TOKEN is not provided' do
      expect do
        Fastlane::Actions::TriggerActionInCircleCiAction.run(
          action: action,
          repo_name: repo_name,
          branch: branch
        )
      end.to raise_error("Please set the CIRCLE_TOKEN environment variable")
    end

    context 'in the SDK monorepo' do
      let(:repo_name) { 'purchases' }
      let(:pipeline_definitions) do
        [
          { id: 'root-pipeline-id', config_source: { file_path: '.circleci/config.yml' } },
          { id: 'android-pipeline-id', config_source: { file_path: 'android/.circleci/config.yml' } }
        ]
      end
      let!(:run_request) do
        stub_request(:post, 'https://circleci.com/api/v2/project/github/RevenueCat/purchases/pipeline/run').
          with(
            body: {
              definition_id: 'android-pipeline-id',
              config: { branch: branch },
              checkout: { branch: branch },
              parameters: { 'action' => action, 'sdk_root' => 'android' }
            },
            headers: headers
          ).
          to_return(status: 201, body: { number: 7 }.to_json, headers: {})
      end

      before do
        allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('android/')
        stub_request(:get, 'https://circleci.com/api/v2/project/github/RevenueCat/purchases').
          with(headers: headers).
          to_return(status: 200, body: { id: 'project-id' }.to_json, headers: {})
        stub_request(:get, 'https://circleci.com/api/v2/projects/project-id/pipeline-definitions').
          with(headers: headers).
          to_return(status: 200, body: { items: pipeline_definitions }.to_json, headers: {})
      end

      it "runs the pipeline of the SDK's folder" do
        Fastlane::Actions::TriggerActionInCircleCiAction.run(
          circle_token: circle_token,
          action: action,
          repo_name: repo_name,
          branch: branch
        )

        expect(run_request).to have_been_requested
        expect(Fastlane::UI).to have_received(:important).with('Workflow: https://app.circleci.com/pipelines/github/RevenueCat/purchases/7')
      end

      it "fails when no pipeline reads the config of the SDK's folder" do
        allow(Fastlane::Helper::ReleaseTagsHelper).to receive(:tag_prefix).and_return('ios/')

        expect do
          Fastlane::Actions::TriggerActionInCircleCiAction.run(
            circle_token: circle_token,
            action: action,
            repo_name: repo_name,
            branch: branch
          )
        end.to raise_error(FastlaneCore::Interface::FastlaneError, %r{No pipeline in purchases's CircleCI project reads ios/.circleci/config.yml})
        expect(run_request).not_to have_been_requested
      end
    end
  end
end
