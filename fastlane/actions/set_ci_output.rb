module Fastlane
  module Actions
    class SetCiOutputAction < Action
      def self.run(params)
        output = ENV["GITHUB_OUTPUT"].to_s
        if output.empty?
          UI.message("Not on GitHub Actions; #{params[:name]}=#{params[:value]}")
          return
        end
        File.open(output, "a") { |file| file.puts("#{params[:name]}=#{params[:value]}") }
      end

      def self.description
        "Pass a value to later CI jobs. The only place that knows how GitHub Actions does this"
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :name,
                                       description: "The output name",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :value,
                                       description: "The value, on one line",
                                       type: String,
                                       verify_block: proc do |value|
                                         UI.user_error!("The value must be one line") if value.include?("\n")
                                       end)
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
