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
                                       type: String)
        ]
      end

      def self.is_supported?(_platform)
        true
      end
    end
  end
end
