require "spaceship"

module Fastlane
  module Actions
    class EnsureNoOpenReviewSubmissionAction < Action
      def self.run(params)
        app_identifier = params[:app_identifier]
        app = Spaceship::ConnectAPI::App.find(app_identifier)
        UI.user_error!("App Store Connect has no app with bundle ID #{app_identifier}") if app.nil?
        platform = Spaceship::ConnectAPI::Platform::IOS

        blocking = app.get_in_progress_review_submissions(platform: platform).reject(&:items_only?)
        unless blocking.empty?
          states = blocking.map(&:state).uniq.join(", ")
          UI.user_error!("App Store Connect has a review submission in progress (#{states}). " \
                         "Remove it in App Store Connect (App Review > Submissions) and run the workflow again.")
        end

        ready = app.get_ready_review_submission(platform: platform, includes: "items")
        if ready && !ready.items.to_a.empty?
          UI.user_error!("App Store Connect has an unsent review submission with items in it. " \
                         "Remove it in App Store Connect (App Review > Submissions) and run the workflow again.")
        end
      end

      def self.description
        "Fail when App Store Connect already holds a review submission that would block a new one"
      end

      def self.details
        "A rejected submission stays \"in progress\" (Unresolved Issues), and a submission that failed half way " \
          "stays \"ready for review\" with the version in it. deliver refuses to submit in both cases, so this " \
          "stops the lane before a build number is used up. Call app_store_connect_api_key first."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :app_identifier,
                                       description: "The bundle identifier of the app",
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
