module Fastlane
  module Actions
    class EnsureGitMatchesRemoteAction < Action
      def self.run(params)
        remote = params[:remote]
        branch = params[:branch]
        tracking = "refs/remotes/#{remote}/#{branch}"
        # The tags come along because check_store_listing compares with the last one.
        Actions.sh("git", "fetch", "--tags", remote, "+refs/heads/#{branch}:#{tracking}")

        local = Actions.sh("git", "rev-parse", "HEAD", log: false).strip
        upstream = Actions.sh("git", "rev-parse", tracking, log: false).strip
        unless local == upstream
          UI.user_error!("The checked out commit #{local[0, 7]} is not #{remote}/#{branch} (#{upstream[0, 7]}). " \
                         "Pull or push until both are the same")
        end

        UI.success("The checked out commit #{local[0, 7]} is #{remote}/#{branch}")
        local
      end

      def self.description
        "Fetch a remote branch and fail unless the checked out commit is its latest commit"
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :remote,
                                       description: "The remote to fetch from",
                                       type: String,
                                       default_value: "origin"),
          FastlaneCore::ConfigItem.new(key: :branch,
                                       description: "The branch to compare with",
                                       type: String,
                                       default_value: "main")
        ]
      end

      def self.return_value
        "The full hash of the checked out commit"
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
