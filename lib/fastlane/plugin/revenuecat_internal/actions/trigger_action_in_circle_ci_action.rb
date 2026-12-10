require 'fastlane/action'
require 'fastlane_core/configuration/config_item'
require 'fastlane_core/ui/ui'
require 'rest-client'
require 'json'
require_relative '../helper/release_tags_helper'

module Fastlane
  UI = FastlaneCore::UI unless Fastlane.const_defined?(:UI)

  module Actions
    class TriggerActionInCircleCiAction < Action
      def self.run(params)
        action = params[:action]
        repo_name = params[:repo_name]
        UI.user_error!("Missing action parameter. Check #{repo_name}'s config.yml for options") unless action

        circle_token = params[:circle_token]
        UI.user_error!("Please set the CIRCLE_TOKEN environment variable") unless circle_token

        branch = params[:branch]
        branch = Actions.git_branch if branch == ""

        headers = { "Circle-Token" => circle_token, "Content-Type" => "application/json", "Accept" => "application/json" }
        project_url = "https://circleci.com/api/v2/project/github/RevenueCat/#{repo_name}"
        sdk_folder = Helper::ReleaseTagsHelper.tag_prefix.chomp('/')
        if sdk_folder.empty?
          data = { parameters: { 'action' => action }, branch: branch }
          url = "#{project_url}/pipeline"
        else
          # CircleCI rejects `/pipeline` in the monorepo project, which checks out code through the GitHub App.
          data = {
            definition_id: sdk_pipeline_id(repo_name, project_url, sdk_folder, headers),
            config: { branch: branch },
            checkout: { branch: branch },
            parameters: { 'action' => action, 'sdk_root' => sdk_folder }
          }
          url = "#{project_url}/pipeline/run"
        end

        resp = RestClient.post(url, data.to_json, headers)
        UI.user_error!("Error triggering CircleCI pipeline. Error: #{resp.body}") unless resp.code == 201

        number = JSON.parse(resp.body)["number"]
        workflow_url = "https://app.circleci.com/pipelines/github/RevenueCat/#{params[:repo_name]}/#{number}"

        UI.important("Workflow: #{workflow_url}")
      end

      private_class_method def self.sdk_pipeline_id(repo_name, project_url, sdk_folder, headers)
        project_id = JSON.parse(RestClient.get(project_url, headers).body)["id"]
        definitions = JSON.parse(RestClient.get("https://circleci.com/api/v2/projects/#{project_id}/pipeline-definitions", headers).body)["items"]
        config_path = "#{sdk_folder}/.circleci/config.yml"
        definition = definitions.find { |candidate| candidate.dig("config_source", "file_path") == config_path }
        UI.user_error!("No pipeline in #{repo_name}'s CircleCI project reads #{config_path}. Create the SDK's pipeline first.") unless definition

        definition["id"]
      end

      def self.description
        "Triggers a CircleCI pipeline passing an action as a parameter. In the SDK monorepo, it runs the pipeline of the SDK's folder."
      end

      def self.authors
        ["Cesar de la Vega"]
      end

      def self.return_value
        "The URL of the triggered CircleCI workflow"
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :circle_token,
                                       env_name: "CIRCLE_TOKEN",
                                       description: "The CircleCI auth token",
                                       optional: false,
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :action,
                                       description: "The action to trigger",
                                       optional: false,
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :repo_name,
                                       env_name: "RC_INTERNAL_REPO_NAME",
                                       description: "Name of the repo of the SDK",
                                       optional: false,
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :branch,
                                       description: "Branch to trigger the pipeline on, defaults to current branch",
                                       optional: false,
                                       type: String)
        ]
      end

      def self.is_supported?(platform)
        true
      end
    end
  end
end
