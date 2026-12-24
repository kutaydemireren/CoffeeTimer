require "open3"
require "shellwords"
require_relative "../helper/time_limit"

module Fastlane
  module Actions
    class CreateGithubReleaseAction < Action
      # Seconds one gh command may take.
      TIME_LIMIT = 60

      def self.run(params)
        tag = params[:tag]
        create = ["gh", "release", "create", tag, "--verify-tag", "--title", params[:title],
                  "--latest", "--notes-file", File.expand_path(params[:notes_file])]
        begin
          repository = remote_url(params[:remote])
          create += ["--repo", repository]
          raise "gh is not installed" unless FastlaneCore::CommandExecutor.which("gh")

          _, _, found = gh("release", "view", tag, "--repo", repository, "--json", "url")
          if found.success?
            UI.important("GitHub already has a release for the tag #{tag}. Skipped")
            return nil
          end

          # Any other reason why the release can't be read, such as no login,
          # makes this command fail too, with a message that explains it.
          url, error, created = gh(*create.drop(1))
          raise failure_message(error, created) unless created.success?

          UI.success("Created the GitHub release #{params[:title]}: #{url.strip}")
          url.strip
        rescue StandardError => e
          UI.important("Could not create the GitHub release: #{e.message}")
          UI.important("Nothing else failed. To create it by hand, run:\n#{create.shelljoin}")
          nil
        end
      end

      def self.remote_url(remote)
        url, error, status = Open3.capture3("git", "remote", "get-url", remote)
        raise error.strip unless status.success?

        url.strip
      end

      def self.gh(*arguments)
        Open3.capture3({ "GH_PROMPT_DISABLED" => "1" }, *TimeLimit.prefix(TIME_LIMIT), "gh", *arguments, stdin_data: "")
      end

      def self.failure_message(error, status)
        return "gh took longer than #{TIME_LIMIT} seconds" if status.signaled?

        error.strip.empty? ? "gh failed (exit status #{status.exitstatus})" : error.strip
      end

      def self.description
        "Create the GitHub release for a tag that is already pushed"
      end

      def self.details
        "Uses the GitHub CLI and its login, so it needs no token of its own. It never fails the lane: when the " \
          "release can't be created, it prints the command that creates it. Skips a tag that already has a release."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :tag,
                                       description: "The tag to create the release for",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :title,
                                       description: "The title of the release",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :notes_file,
                                       description: "The file with the text of the release",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :remote,
                                       description: "The git remote of the GitHub repository",
                                       type: String,
                                       default_value: "origin")
        ]
      end

      def self.return_value
        "The URL of the new release, or nil if none was created"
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
