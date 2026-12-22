require "plist"
require "tmpdir"

module Fastlane
  module Actions
    class SignAppAdHocAction < Action
      def self.run(params)
        app = params[:app_path]
        team_id = params[:team_id]
        entitlements = {
          "application-identifier" => "#{team_id}.#{params[:app_identifier]}",
          "com.apple.developer.team-identifier" => team_id,
          "get-task-allow" => false
        }

        Dir.mktmpdir do |directory|
          path = File.join(directory, "app.entitlements")
          File.write(path, Plist::Emit.dump(entitlements))
          Actions.sh("codesign", "--force", "--sign", "-", "--timestamp=none", "--generate-entitlement-der", "--entitlements", path, app)
        end
        Actions.sh("codesign", "--verify", "--deep", "--strict", app)
      end

      def self.description
        "Give an unsigned app an ad hoc signature that carries its App ID entitlements"
      end

      def self.details
        "The App Store export reads the entitlements from this signature. CoffeeTimer has no capabilities, so the " \
          "App ID entitlements are all it needs. If you add a capability (push, App Groups, iCloud ...), add its " \
          "entitlements here too, or the exported app will not have them."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :app_path,
                                       description: "The .app to sign",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :app_identifier,
                                       description: "The bundle identifier of the app",
                                       type: String,
                                       default_value: CredentialsManager::AppfileConfig.try_fetch_value(:app_identifier),
                                       default_value_dynamic: true),
          FastlaneCore::ConfigItem.new(key: :team_id,
                                       description: "The Apple developer team ID",
                                       type: String,
                                       default_value: CredentialsManager::AppfileConfig.try_fetch_value(:team_id),
                                       default_value_dynamic: true)
        ]
      end

      def self.authors
        ["CoffeeTimer"]
      end

      def self.is_supported?(platform)
        platform == :ios
      end
    end
  end
end
