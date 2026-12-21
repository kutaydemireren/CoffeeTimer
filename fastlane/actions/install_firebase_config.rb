require "fileutils"

module Fastlane
  module Actions
    class InstallFirebaseConfigAction < Action
      def self.run(params)
        destination = File.expand_path(params[:destination])

        if params[:content_base64]
          other_action.write_base64_file(content_base64: params[:content_base64], path: destination)
          unless system("plutil", "-lint", "-s", destination, out: File::NULL, err: File::NULL)
            FileUtils.rm_f(destination)
            UI.user_error!("The decoded #{File.basename(destination)} is not a valid property list")
          end
        elsif File.exist?(destination)
          UI.message("Keeping the existing #{File.basename(destination)}")
        elsif params[:placeholder]
          FileUtils.cp(params[:placeholder], destination)
          UI.success("Installed the placeholder #{File.basename(destination)}")
        else
          UI.user_error!("Pass content_base64 or placeholder")
        end
      end

      def self.description
        "Put GoogleService-Info.plist in place, from a Base64 secret or from a placeholder file"
      end

      def self.details
        "The placeholder never replaces a file that is already there. With content_base64 an existing file is an error."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :destination,
                                       description: "Where the app target expects GoogleService-Info.plist",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :placeholder,
                                       description: "A file with fake values, for builds that need no real Firebase project",
                                       type: String,
                                       optional: true,
                                       conflicting_options: [:content_base64]),
          FastlaneCore::ConfigItem.new(key: :content_base64,
                                       description: "The Base64 encoded real file. Never printed",
                                       type: String,
                                       sensitive: true,
                                       optional: true,
                                       conflicting_options: [:placeholder])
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
