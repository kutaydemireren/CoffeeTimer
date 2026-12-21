module Fastlane
  module Actions
    class ReadWhatsNewAction < Action
      # App Store Connect limit for the "What's New" text.
      MAX_LENGTH = 4000

      def self.run(params)
        path = params[:path]
        name = File.basename(path)
        UI.user_error!("Missing release notes file #{path}") unless File.file?(path)

        section = File.read(path, encoding: "UTF-8").split(/^## /).find { |part| part.start_with?("What's New") }
        UI.user_error!("#{name} has no '## What's New' section") if section.nil?

        match = section.match(/^```[^\n]*\n(.*?)^```/m)
        UI.user_error!("The 'What's New' section of #{name} has no fenced text block") if match.nil?

        text = match[1].strip
        UI.user_error!("The What's New text in #{name} is empty") if text.empty?
        UI.user_error!("The What's New text is #{text.length} characters; App Store Connect allows #{MAX_LENGTH}") if text.length > MAX_LENGTH
        text
      end

      def self.description
        "Read the App Store What's New text from a release notes file"
      end

      def self.details
        "The text is the first fenced code block under the \"## What's New\" heading."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :path,
                                       description: "The release notes Markdown file",
                                       type: String)
        ]
      end

      def self.return_value
        "The What's New text"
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
