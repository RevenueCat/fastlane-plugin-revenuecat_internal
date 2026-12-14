require 'fastlane/action'
require 'fastlane_core/configuration/config_item'
require_relative '../helper/sentry_snapshots_helper'

module Fastlane
  module Actions
    class StageAndUploadSnapshotsToSentryAction < Action
      def self.run(params)
        Helper::SentrySnapshotsHelper.with_staged_snapshots(params[:snapshots]) do |snapshot_dir|
          metadata = other_action.sentry_ci_metadata(
            org_slug: params[:org_slug],
            project_slug: params[:project_slug]
          )
          if Actions.git_branch == params[:main_branch]
            ENV["SENTRY_ORG"] = params[:org_slug]
            ENV["SENTRY_PROJECT"] = params[:project_slug]
            unless Helper.const_defined?(:SentryHelper, false)
              UI.user_error!("fastlane-plugin-sentry must be installed to upload snapshots")
            end
            sentry_helper = Helper.const_get(:SentryHelper, false)
            sentry_cli = sentry_helper.find_and_check_sentry_cli_path!({})
            Helper::SentrySnapshotsHelper.ensure_no_partial_run!(
              snapshot_dir,
              params[:app_id],
              sentry_cli,
              params[:main_branch],
              override: params[:snapshot_count_override]
            )
          end
          other_action.sentry_upload_snapshots(
            metadata.merge(
              path: snapshot_dir,
              app_id: params[:app_id]
            )
          )
        end
      end

      def self.description
        "Stages snapshot PNGs with generated or existing JSON sidecars, then uploads them using fastlane-plugin-sentry."
      end

      def self.authors
        ["Rick van der Linden"]
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :snapshots,
                                       description: "Snapshots with path, relative_path, and either metadata or sidecar_path",
                                       optional: false,
                                       type: Array),
          FastlaneCore::ConfigItem.new(key: :app_id,
                                       description: "Sentry Snapshots app id",
                                       optional: false,
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :org_slug,
                                       description: "Sentry organization slug",
                                       optional: false,
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :project_slug,
                                       description: "Sentry project slug",
                                       optional: false,
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :main_branch,
                                       description: "Branch whose uploads form the shared snapshot baseline",
                                       optional: true,
                                       default_value: "main",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :snapshot_count_override,
                                       env_name: "SNAPSHOT_COUNT_OVERRIDE",
                                       description: "Allow a main-branch upload that is much smaller than its baseline",
                                       optional: true,
                                       default_value: false,
                                       type: Fastlane::Boolean)
        ]
      end

      def self.is_supported?(_platform)
        true
      end
    end
  end
end
