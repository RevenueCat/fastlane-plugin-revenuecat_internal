require 'fastlane_core/ui/ui'
require 'fastlane/action'
require 'fileutils'
require 'json'
require 'pathname'
require 'rbconfig'
require 'tmpdir'

module Fastlane
  UI = FastlaneCore::UI unless Fastlane.const_defined?(:UI)

  module Helper
    # Uploads a directory of snapshot images to Sentry Snapshots: refuses
    # partial runs that would corrupt the main baseline, uploads only images
    # that changed vs that baseline (Sentry bills per image), and falls back
    # to a full upload when no baseline exists or the diff fails.
    class SentrySnapshotsHelper
      # layout_changed is sentry-cli's status for an odiff dimension change; it is
      # a real change and must be uploaded like changed/added, not skipped.
      CHANGED_STATUSES = %w[changed layout_changed added].freeze

      def self.with_staged_snapshots(snapshots)
        UI.user_error!("No snapshots provided for Sentry upload") if snapshots.nil? || snapshots.empty?

        relative_paths = snapshots.map { |snapshot| snapshot_value(snapshot, :relative_path) }
        duplicate_paths = relative_paths
                          .group_by { |path| path.to_s.downcase }
                          .values
                          .select { |paths| paths.length > 1 }
                          .flatten
                          .uniq
        unless duplicate_paths.empty?
          UI.user_error!("Duplicate Sentry snapshot paths: #{duplicate_paths.join(', ')}")
        end

        Dir.mktmpdir("sentry-snapshots") do |snapshot_dir|
          snapshots.each { |snapshot| stage_snapshot(snapshot, snapshot_dir) }
          yield(snapshot_dir)
        end
      end

      def self.stage_snapshot(snapshot, snapshot_dir)
        image_path = snapshot_value(snapshot, :path)
        relative_path = snapshot_value(snapshot, :relative_path)
        metadata = snapshot_value(snapshot, :metadata)
        sidecar_path = snapshot_value(snapshot, :sidecar_path)

        UI.user_error!("Snapshot image does not exist: #{image_path}") unless image_path && File.file?(image_path)
        validate_relative_path!(relative_path)
        if metadata.nil? == sidecar_path.nil?
          UI.user_error!("Snapshot '#{relative_path}' must provide exactly one of metadata or sidecar_path")
        end

        destination = File.join(snapshot_dir, relative_path)
        FileUtils.mkdir_p(File.dirname(destination))
        FileUtils.cp(image_path, destination)

        sidecar_destination = destination.sub(/\.png\z/i, ".json")
        if metadata
          stage_metadata(metadata, relative_path, sidecar_destination)
        else
          stage_sidecar(sidecar_path, sidecar_destination)
        end
      rescue JSON::ParserError => e
        UI.user_error!("Invalid Sentry snapshot sidecar '#{sidecar_path}': #{e.message}")
      end

      def self.stage_metadata(metadata, relative_path, sidecar_destination)
        UI.user_error!("Snapshot metadata must be a hash: #{relative_path}") unless metadata.kind_of?(Hash)
        File.write(sidecar_destination, JSON.pretty_generate(metadata))
      end

      def self.stage_sidecar(sidecar_path, sidecar_destination)
        UI.user_error!("Snapshot sidecar does not exist: #{sidecar_path}") unless File.file?(sidecar_path)
        parsed_sidecar = JSON.parse(File.read(sidecar_path))
        unless parsed_sidecar.kind_of?(Hash)
          UI.user_error!("Snapshot sidecar must contain a JSON object: #{sidecar_path}")
        end
        FileUtils.cp(sidecar_path, sidecar_destination)
      end

      def self.validate_relative_path!(relative_path)
        raw_path = relative_path.to_s
        path = Pathname.new(raw_path)
        invalid = raw_path.empty? || path.absolute? || path.cleanpath.to_s != raw_path ||
                  path.each_filename.include?("..") || !File.extname(raw_path).casecmp(".png").zero?
        UI.user_error!("Invalid Sentry snapshot relative path: #{relative_path}") if invalid
      end

      def self.snapshot_value(snapshot, key)
        snapshot[key] || snapshot[key.to_s]
      end

      def self.upload_snapshots(export_dir:, app_id:, sentry_cli:, min_count:, main_branch:, current_branch:)
        ensure_min_count!(export_dir, min_count)
        ensure_no_partial_run!(export_dir, app_id, sentry_cli, main_branch) if current_branch == main_branch

        upload_dir, all_names_file = select_changed_snapshots(export_dir, app_id, sentry_cli, main_branch)
        if upload_dir
          changed = png_count(upload_dir)
          # sentry-cli's `snapshots upload` early-returns on an empty directory
          # without creating a snapshot (and never reads --all-image-file-names-file),
          # so a zero-change selective upload would leave the PR with no snapshot at
          # all. Nothing changed vs the baseline, so there is nothing to diff: skip.
          # TODO: drop this skip once sentry-cli can record an all-unchanged snapshot
          # from a full name list (https://github.com/getsentry/sentry-cli/issues/3391).
          if changed.zero?
            UI.success("No snapshots changed vs the #{main_branch} baseline; skipping upload (nothing to diff).")
            return
          end
          UI.success("Selective upload: #{changed} changed images (of #{png_count(export_dir)})")
          Actions.sh(sentry_cli, "snapshots", "upload", "--app-id", app_id,
                     "--selective", "--all-image-file-names-file", all_names_file, upload_dir)
        else
          Actions.sh(sentry_cli, "snapshots", "upload", "--app-id", app_id, export_dir)
        end
      end

      def self.ensure_min_count!(export_dir, min_count)
        image_count = png_count(export_dir)
        return if image_count >= min_count

        UI.user_error!("Only #{image_count} snapshots were generated in #{export_dir} (expected at least #{min_count}). " \
                       "A partial run uploaded as a baseline would mark the missing snapshots as removed on every open PR.")
      end

      # Only the main branch's upload replaces the shared baseline; a partial
      # upload from any other branch affects nothing but that PR's own diff.
      def self.ensure_no_partial_run!(export_dir, app_id, sentry_cli, main_branch, override: false)
        return if override || ENV["SNAPSHOT_COUNT_OVERRIDE"] == "1"

        base_dir = File.join(Dir.mktmpdir("snapshots"), "baseline-count")
        begin
          download_baseline(base_dir, app_id, sentry_cli, main_branch)
        rescue StandardError => e
          UI.user_error!("Could not download the baseline for the partial-run check (#{e.message}). " \
                         "Refusing to upload unverified; set SNAPSHOT_COUNT_OVERRIDE=1 to bypass (e.g. the first-ever upload).")
        end
        baseline = png_count(base_dir)
        return if baseline.zero?

        generated = png_count(export_dir)
        return if generated >= (baseline * 0.9).floor

        UI.user_error!("Generated #{generated} snapshots; the #{main_branch} baseline has #{baseline}. " \
                       "Refusing to upload what looks like a partial run. Set SNAPSHOT_COUNT_OVERRIDE=1 for intentional removals.")
      end

      # Stages only changed/added images (with their .json sidecars, which
      # carry display names and tags) for a --selective upload. Returns
      # [upload_dir, all_names_file], or nil on any failure (callers then
      # full-upload).
      def self.select_changed_snapshots(export_dir, app_id, sentry_cli, main_branch)
        work_dir = Dir.mktmpdir("snapshots")
        base_dir = File.join(work_dir, "base")
        download_baseline(base_dir, app_id, sentry_cli, main_branch)
        return nil if png_count(base_dir).zero?

        diff_json = Actions.sh(sentry_cli, "snapshots", "diff", base_dir, export_dir, log: false)
        results = JSON.parse(diff_json[/\{.*\}/m])
        log_diff_summary(results["summary"])
        # The diff reports one entry per image with a status; there are no
        # top-level changed/added arrays.
        changed = (results["images"] || [])
                  .select { |image| CHANGED_STATUSES.include?(image["status"]) }
                  .map { |image| image["name"] }

        upload_dir = File.join(work_dir, "changed")
        stage_images(changed, export_dir, upload_dir)

        # The complete name list lets Sentry distinguish skipped from removed.
        all_names_file = File.join(work_dir, "snapshot-names.txt")
        all_names = png_paths(export_dir).map { |f| f.delete_prefix("#{export_dir}/") }.sort
        File.write(all_names_file, "#{all_names.join("\n")}\n")

        [upload_dir, all_names_file]
      rescue StandardError => e
        UI.important("Selective snapshot diff failed (#{e.message}); falling back to full upload")
        nil
      end

      # Relative paths throughout, so nested exports survive the copy. Each
      # image's .json sidecar (display name, tags) rides along when present.
      def self.stage_images(changed, export_dir, upload_dir)
        FileUtils.mkdir_p(upload_dir)
        changed.each do |name|
          relative = name.to_s
          [relative, relative.sub(/\.png\z/i, ".json")].each do |staged_relative|
            source = File.join(export_dir, staged_relative)
            next unless File.exist?(source)

            destination = File.join(upload_dir, staged_relative)
            FileUtils.mkdir_p(File.dirname(destination))
            FileUtils.cp(source, destination)
          end
        end
      end

      def self.log_diff_summary(summary)
        return if summary.nil?

        UI.message("Snapshot diff vs baseline: #{summary['changed']} changed, #{summary['added']} added, " \
                   "#{summary['unchanged']} unchanged, #{summary['removed']} removed")
      end

      def self.download_baseline(base_dir, app_id, sentry_cli, main_branch)
        FileUtils.rm_rf(base_dir)
        args = [sentry_cli, "snapshots", "download", "--app-id", app_id, "--branch", main_branch, "--output", base_dir]
        # sentry-cli's Linux build omits Content-Length on the download request and
        # Sentry rejects it with HTTP 411; forcing the header restores the download.
        # macOS sends it already, so scope the workaround to Linux.
        args += ["--header", "Content-Length:0"] if linux?
        Actions.sh(*args, log: false)
      end

      def self.linux?
        RbConfig::CONFIG["host_os"].to_s.include?("linux")
      end

      def self.png_count(dir)
        png_paths(dir).count
      end

      def self.png_paths(dir)
        Dir.glob("#{dir}/**/*").select do |path|
          File.file?(path) && File.extname(path).casecmp(".png").zero?
        end
      end
    end
  end
end
