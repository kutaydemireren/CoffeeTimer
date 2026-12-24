require "fastimage"
require "open3"

module Fastlane
  module Actions
    class CheckStoreListingAction < Action
      LOCALE = "en-US"
      RELEASE_NOTES = "release_notes.txt"
      # The managed text files and their App Store Connect limits in characters.
      TEXT_LIMITS = {
        "subtitle.txt" => 30,
        "description.txt" => 4000,
        "keywords.txt" => 100,
        "promotional_text.txt" => 170,
        RELEASE_NOTES => 4000
      }.freeze
      # The app runs on iPhone and iPad, so App Store Connect needs both. It
      # scales these sizes down for the smaller devices.
      SCREENSHOT_SIZES = {
        "iPhone 6.9\"" => [1320, 2868],
        "iPad 13\"" => [2064, 2752]
      }.freeze
      SCREENSHOTS_PER_DEVICE = (1..10).freeze
      IMAGE_EXTENSIONS = { png: %w[.png], jpeg: %w[.jpg .jpeg] }.freeze
      # Release tags look like 1.2.0(1): the version and the build number.
      RELEASE_TAG = /\A(\d+\.\d+\.\d+)\(\d+\)\z/

      def self.run(params)
        problems = text_problems(params[:metadata_path]) + screenshot_problems(params[:screenshots_path])
        UI.user_error!("The App Store listing is not ready:\n- #{problems.join("\n- ")}") if problems.any?

        release_notes = File.join(params[:metadata_path], LOCALE, RELEASE_NOTES)
        check_changed(release_notes, previous_release_tag(File.dirname(release_notes), params[:version]))
        UI.success("The App Store text and screenshots are ready")
      end

      def self.text_problems(folder)
        return ["#{folder} is missing"] unless File.directory?(folder)

        managed = TEXT_LIMITS.keys.map { |name| File.join(LOCALE, name) }
        # upload_to_app_store would upload any other metadata file it finds here.
        problems = (files_in(folder) - managed).map { |name| "#{name} is not a managed file, remove it from #{folder}" }

        # The languages without a folder of their own get the text in "default".
        default = File.join(folder, "default")
        unless File.exist?(default) && File.realpath(default) == File.realpath(File.join(folder, LOCALE))
          problems << "#{default} must be a link to #{LOCALE}"
        end

        TEXT_LIMITS.each do |name, limit|
          path = File.join(folder, LOCALE, name)
          next problems << "#{name} is missing" unless File.file?(path)

          text = File.read(path, encoding: "UTF-8").strip
          problems << "#{name} is empty" if text.empty?
          problems << "#{name} is #{text.length} characters; App Store Connect allows #{limit}" if text.length > limit
          problems << "keywords.txt must be one line of keywords separated by commas without spaces around them" if name == "keywords.txt" && !valid_keywords?(text)
        end
        problems
      end

      def self.valid_keywords?(text)
        !text.include?("\n") && text.split(",", -1).all? { |keyword| !keyword.empty? && keyword == keyword.strip }
      end

      def self.screenshot_problems(folder)
        return ["The screenshots folder #{folder} is missing"] unless File.directory?(folder)

        problems = []
        counts = SCREENSHOT_SIZES.transform_values { 0 }
        files_in(folder).each do |name|
          path = File.join(folder, name)
          type = FastImage.type(path)
          if File.dirname(name) != LOCALE
            problems << "#{name} must be in #{File.join(folder, LOCALE)}"
          elsif !IMAGE_EXTENSIONS.fetch(type, []).include?(File.extname(name).downcase)
            problems << "#{name} is not a PNG or JPEG file with the matching extension"
          else
            size = FastImage.size(path)
            device = SCREENSHOT_SIZES.key(size.to_a.sort)
            device ? counts[device] += 1 : problems << "#{name} is #{size.to_a.join('x')}; allowed: #{allowed_sizes}"
          end
        end

        counts.each do |device, count|
          next if SCREENSHOTS_PER_DEVICE.cover?(count)

          problems << "#{count} #{device} screenshots; #{SCREENSHOTS_PER_DEVICE.min} to #{SCREENSHOTS_PER_DEVICE.max} are needed"
        end
        problems
      end

      def self.allowed_sizes
        SCREENSHOT_SIZES.map { |device, (short, long)| "#{short}x#{long} or #{long}x#{short} (#{device})" }.join(", ")
      end

      def self.files_in(folder)
        Dir.glob("**/*", base: folder).select { |name| File.file?(File.join(folder, name)) }.sort
      end

      # The latest release tag of another version. Tags of the same version don't
      # count: a rejected version may be submitted again with the same text.
      # last_git_tag can't leave tags out.
      def self.previous_release_tag(folder, version)
        output, status = Open3.capture2e("git", "tag", "--list", "--sort=-creatordate", chdir: folder)
        UI.user_error!("Could not list the git tags: #{output}") unless status.success?
        output.lines(chomp: true).find { |tag| (match = RELEASE_TAG.match(tag)) && match[1] != version }
      end

      def self.check_changed(path, tag)
        if tag.nil?
          UI.important("No release tag of another version found, so not checking that the release notes changed")
          return
        end

        # Exit status 0: same as in the tag. 1: changed, or not in the tag yet.
        output, status = Open3.capture2e("git", "diff", "--quiet", "refs/tags/#{tag}", "--", File.basename(path), chdir: File.dirname(path))
        case status.exitstatus
        when 0 then UI.user_error!("#{RELEASE_NOTES} has not changed since #{tag}. Write the text for the new version")
        when 1 then UI.message("The release notes changed since #{tag}")
        else UI.user_error!("Could not compare the release notes with #{tag}: #{output}")
        end
      end

      def self.description
        "Check the App Store text and screenshots"
      end

      def self.details
        "The metadata folder must hold exactly the managed text files, each within its App Store limit. The " \
          "release notes must differ from the last release of another version. The screenshots must be PNG or " \
          "JPEG files in the sizes of the largest iPhone and iPad, 1 to 10 for each. Uses no network."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :metadata_path,
                                       description: "The metadata folder that upload_to_app_store reads",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :screenshots_path,
                                       description: "The folder that holds the screenshots in en-US",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :version,
                                       description: "The version to release, for example 1.2.0",
                                       type: String)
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
