require "open3"

module Fastlane
  module Actions
    class CheckReleaseNotesAction < Action
      RELEASE_NOTES = "en-US/release_notes.txt"
      # App Store Connect limit for the "What's New" text.
      MAX_LENGTH = 4000
      # Release tags look like 1.2.0(1): the version and the build number.
      RELEASE_TAG = /\A(\d+\.\d+\.\d+)\(\d+\)\z/

      def self.run(params)
        folder = params[:metadata_path]
        path = File.join(folder, RELEASE_NOTES)
        UI.user_error!("Missing release notes file #{path}") unless File.file?(path)

        text = File.read(path, encoding: "UTF-8").strip
        UI.user_error!("#{RELEASE_NOTES} is empty") if text.empty?
        UI.user_error!("#{RELEASE_NOTES} is #{text.length} characters; App Store Connect allows #{MAX_LENGTH}") if text.length > MAX_LENGTH

        # upload_to_app_store would upload any other metadata file it finds here.
        others = Dir.glob("**/*", base: folder).select { |name| File.file?(File.join(folder, name)) } - [RELEASE_NOTES]
        UI.user_error!("Only #{RELEASE_NOTES} may be in #{folder}, found: #{others.join(', ')}") if others.any?

        check_changed(path, previous_release_tag(File.dirname(path), params[:version]))
        UI.success("Release notes are ready (#{text.length} characters)")
      end

      # The latest release tag of another version. Tags of the same version don't
      # count: a rejected version may be submitted again with the same text.
      # last_git_tag can't leave tags out.
      def self.previous_release_tag(folder, version)
        output, status = Open3.capture2e("git", "tag", "--list", "--sort=-creatordate", chdir: folder)
        UI.user_error!("Could not list the git tags: #{output}") unless status.success?
        output.lines(chomp: true).find { |tag| (match = RELEASE_TAG.match(tag)) && match[1] != version }
      end

      def self.check_changed(path, tag)
        if tag.nil?
          UI.important("No release tag of another version found, so not checking that the release notes changed")
          return
        end

        # Exit status 0: same as in the tag. 1: changed, or not in the tag yet.
        output, status = Open3.capture2e("git", "diff", "--quiet", "refs/tags/#{tag}", "--", File.basename(path), chdir: File.dirname(path))
        case status.exitstatus
        when 0 then UI.user_error!("#{RELEASE_NOTES} has not changed since #{tag}. Write the text for the new version")
        when 1 then UI.message("The release notes changed since #{tag}")
        else UI.user_error!("Could not compare the release notes with #{tag}: #{output}")
        end
      end

      def self.description
        "Check the App Store What's New text before a release"
      end

      def self.details
        "The text must exist, fit the App Store limit, differ from the last release of another version and be the only file in the metadata folder."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :metadata_path,
                                       description: "The metadata folder that upload_to_app_store reads",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :version,
                                       description: "The version to release, for example 1.2.0",
                                       type: String)
        ]
      end

      def self.authors
        ["CoffeeTimer"]
      end

      def self.is_supported?(platform)
        true
      end
    end
  end
end
