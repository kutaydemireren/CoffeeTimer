require "cfpropertylist"
require "fileutils"

module Fastlane
  module Actions
    class InstallFirebaseConfigAction < Action
      # The keys that identify a Firebase project. The real file must not share
      # any of them with the placeholder.
      PROJECT_KEYS = %w[GOOGLE_APP_ID API_KEY GCM_SENDER_ID PROJECT_ID STORAGE_BUCKET].freeze

      def self.run(params)
        destination = File.expand_path(params[:destination])

        if params[:source]
          source = File.expand_path(params[:source])
          problem = problem_with(source, params[:placeholder], params[:app_identifier])
          UI.user_error!("The Firebase configuration to install #{problem}") if problem
          FileUtils.cp(source, destination) unless File.identical?(source, destination)
          UI.success("Installed the real #{File.basename(destination)}")
        elsif File.exist?(destination)
          UI.message("Keeping the existing #{File.basename(destination)}")
        else
          FileUtils.cp(params[:placeholder], destination)
          UI.success("Installed the placeholder #{File.basename(destination)}")
        end
      end

      # Says what is wrong with the real file, or returns nil. The text names
      # keys only, never values, so they stay out of the log.
      def self.problem_with(path, placeholder_path, app_identifier)
        config = read_plist(path)
        return "is not a property list with a dictionary in it" if config.nil?
        return "has a BUNDLE_ID other than #{app_identifier}" unless config["BUNDLE_ID"] == app_identifier
        return "has no GOOGLE_APP_ID" if config["GOOGLE_APP_ID"].to_s.strip.empty?

        placeholder = read_plist(placeholder_path)
        UI.user_error!("Could not read the placeholder #{placeholder_path}") if placeholder.nil?
        fake = PROJECT_KEYS.select { |key| config[key] && config[key] == placeholder[key] }
        "has placeholder values for #{fake.join(', ')}" unless fake.empty?
      end

      def self.read_plist(path)
        plist = CFPropertyList.native_types(CFPropertyList::List.new(data: File.binread(path)).value)
        plist if plist.kind_of?(Hash)
      rescue StandardError
        # No details: they could quote the file.
        nil
      end

      def self.description
        "Put GoogleService-Info.plist in place, from the real file or from a placeholder"
      end

      def self.details
        "The placeholder never replaces a file that is already there. With source the file is " \
          "replaced, after a check that source is the app's real Firebase configuration."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :destination,
                                       description: "Where the app target expects GoogleService-Info.plist",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :placeholder,
                                       description: "A file with fake values. Installed when source is left out; " \
                                                    "otherwise source must not contain its values",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :source,
                                       description: "The path of the real file. Its values are never printed",
                                       type: String,
                                       optional: true),
          FastlaneCore::ConfigItem.new(key: :app_identifier,
                                       description: "The BUNDLE_ID the real file must have",
                                       type: String,
                                       default_value: CredentialsManager::AppfileConfig.try_fetch_value(:app_identifier),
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
