module Fastlane
  module Actions
    class PushTagWithTokenAction < Action
      def self.run(params)
        # Git reads these variables as configuration, so the token is never in a
        # file, a remote URL, a command line or the log.
        git_config = {
          "GIT_CONFIG_COUNT" => "1",
          "GIT_CONFIG_KEY_0" => "http.#{params[:server_url]}/.extraheader",
          "GIT_CONFIG_VALUE_0" => "Authorization: Basic #{["x-access-token:#{params[:token]}"].pack('m0')}",
          "GIT_TERMINAL_PROMPT" => "0"
        }
        previous = git_config.keys.to_h { |name| [name, ENV[name]] }
        begin
          ENV.update(git_config)
          other_action.push_git_tags(tag: params[:tag])
        ensure
          ENV.update(previous)
        end
      end

      def self.description
        "Push one tag to origin over HTTPS with a GitHub token that only this push can use"
      end

      def self.details
        "The checkout keeps no credentials, so nothing else in the job, such as the installed gems, finds a token in the git configuration."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :tag,
                                       description: "The tag to push",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :token,
                                       description: "A GitHub token that may write to the repository. Never printed",
                                       type: String,
                                       sensitive: true),
          FastlaneCore::ConfigItem.new(key: :server_url,
                                       description: "The GitHub server the token is sent to",
                                       type: String,
                                       default_value: "https://github.com")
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
