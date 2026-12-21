require "fileutils"

module Fastlane
  module Actions
    class WriteBase64FileAction < Action
      def self.run(params)
        # Strict decoding, after dropping the line breaks `base64` adds.
        content = params[:content_base64].gsub(/\s/, "").unpack1("m0")
        UI.user_error!("The Base64 content for #{File.basename(params[:path])} is empty") if content.empty?

        path = File.expand_path(params[:path])
        UI.user_error!("#{path} already exists; not overwriting it") if File.exist?(path)
        FileUtils.mkdir_p(File.dirname(path))
        File.open(path, File::WRONLY | File::CREAT | File::EXCL, 0o600) { |file| file.binmode.write(content) }
        UI.success("Wrote #{path}")
        path
      rescue ArgumentError
        # No details: they could quote the secret.
        UI.user_error!("The content for #{File.basename(params[:path])} is not valid Base64")
      end

      def self.description
        "Decode a Base64 secret into a new file only the current user can read, without printing it"
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :content_base64,
                                       description: "The Base64 encoded content",
                                       type: String,
                                       sensitive: true),
          FastlaneCore::ConfigItem.new(key: :path,
                                       description: "The file to write. It must not exist yet",
                                       type: String)
        ]
      end

      def self.return_value
        "The absolute path of the file"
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
