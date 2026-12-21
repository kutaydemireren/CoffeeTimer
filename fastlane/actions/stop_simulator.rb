require_relative "../helper/time_limit"

module Fastlane
  module Actions
    class StopSimulatorAction < Action
      def self.run(params)
        udid = params[:udid] || lane_context[SharedValues::BOOTED_SIMULATOR_UDID]
        if udid.nil?
          UI.message("No simulator to stop")
          return
        end

        # The block keeps a non-zero exit status from failing the lane.
        Actions.sh(*TimeLimit.prefix(params[:timeout]), "pkill", "-9", "-f", "launchd_sim.*#{udid}") do |status, _, _|
          UI.important("Could not stop simulator #{udid} (#{status})") unless status.success?
        end
        lane_context.delete(SharedValues::BOOTED_SIMULATOR_UDID)
      rescue StandardError => e
        UI.important("Could not stop the simulator: #{e.message}")
      end

      def self.description
        "Force-stop the simulator that boot_simulator booted. Never fails the lane"
      end

      def self.details
        "Kills the simulator's launchd_sim process. A clean `simctl shutdown` needs the simulator to " \
          "cooperate, and on a starved CI runner it hung until the runner was lost."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :udid,
                                       description: "The simulator to stop. Defaults to the one boot_simulator booted; " \
                                                    "a simulator that was already running is left alone",
                                       type: String,
                                       optional: true),
          FastlaneCore::ConfigItem.new(key: :timeout,
                                       description: "Seconds before giving up",
                                       type: Integer,
                                       default_value: 2 * 60)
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
