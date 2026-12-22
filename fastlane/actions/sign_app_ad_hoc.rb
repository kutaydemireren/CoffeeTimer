require "plist"
require "tmpdir"

module Fastlane
  module Actions
    class SignAppAdHocAction < Action
      def self.run(params)
        app = params[:app_path]
        team_id = params[:team_id]
        refuse_nested_apps(app)
        nested_code(app).each { |path| sign_nested(path) }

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

      # The embedded frameworks and libraries, innermost first, because signing
      # a bundle seals the code inside it.
      def self.nested_code(app)
        Dir.glob(File.join(app, "**", "*.{framework,dylib}")).sort_by { |path| [-path.count("/"), path] }
      end

      # Checks each item by itself: in an iOS app, `codesign --verify --deep`
      # on the app doesn't notice a framework without a proper signature.
      def self.sign_nested(path)
        Actions.sh("codesign", "--force", "--sign", "-", "--timestamp=none", path)
        Actions.sh("codesign", "--verify", "--strict", path)
      end

      # App extensions and embedded apps have entitlements of their own, which
      # an ad hoc signature without them would drop from the exported app.
      def self.refuse_nested_apps(app)
        found = Dir.glob(File.join(app, "**", "*.{appex,app}"))
        return if found.empty?

        UI.user_error!("sign_app_ad_hoc can't sign #{found.map { |path| File.basename(path) }.join(', ')}: " \
                       "add support for its entitlements first")
      end

      def self.description
        "Ad hoc sign an unsigned app, with its App ID entitlements, and the frameworks in it"
      end

      def self.details
        "The App Store export reads the entitlements from this signature. CoffeeTimer has no capabilities, so the " \
          "App ID entitlements are all it needs. If you add a capability (push, App Groups, iCloud ...), add its " \
          "entitlements here too, or the exported app will not have them. The frameworks need a signature too: Xcode " \
          "embeds a stub for each static framework of a Swift package, and without signing the stub's identifier " \
          "is the linker's 'arm64-apple'. The export takes the identifier from the archive, so the App Store then " \
          "rejects the framework as not properly signed."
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
