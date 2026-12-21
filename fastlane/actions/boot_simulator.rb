require "fastlane_core/device_manager"
require_relative "../helper/time_limit"

module Fastlane
  module Actions
    module SharedValues
      BOOTED_SIMULATOR_UDID = :BOOTED_SIMULATOR_UDID
    end

    class BootSimulatorAction < Action
      LOAD_CHECK_INTERVAL = 30

      def self.run(params)
        device = find_device(params[:name], params[:os_version])
        if device.state == "Booted"
          UI.message("#{device.name} (#{device.os_version}) is already booted")
          return device.udid
        end

        # Set before booting, so that stop_simulator also cleans up a boot that hangs.
        lane_context[SharedValues::BOOTED_SIMULATOR_UDID] = device.udid
        Actions.sh(*TimeLimit.prefix(params[:boot_timeout]), "xcrun", "simctl", "boot", device.udid)
        Actions.sh(*TimeLimit.prefix(params[:boot_timeout]), "xcrun", "simctl", "bootstatus", device.udid, "-b")
        wait_for_load(params[:max_load], params[:load_timeout])
        device.udid
      end

      def self.find_device(name, os_version)
        devices = FastlaneCore::DeviceManager.simulators("iOS").select { |device| device.name == name }
        devices = devices.select { |device| device.os_version == os_version } if os_version
        device = devices.max_by { |candidate| Gem::Version.new(candidate.os_version) }
        UI.user_error!("No available simulator named '#{name}'#{" with iOS #{os_version}" if os_version}") if device.nil?
        device
      end

      def self.wait_for_load(max_load, timeout)
        deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
        loop do
          load = Actions.sh("sysctl", "-n", "vm.loadavg", log: false)[/\d+[.,]\d+/].tr(",", ".").to_f
          UI.message("1-minute load average: #{load.round}")
          return if load < max_load
          if Process.clock_gettime(Process::CLOCK_MONOTONIC) >= deadline
            UI.important("The load is still high after #{timeout / 60} minutes; going on anyway")
            return
          end
          sleep(LOAD_CHECK_INTERVAL)
        end
      end

      def self.description
        "Boot an iOS simulator and wait until the machine has calmed down"
      end

      def self.details
        "A booted simulator loads a hosted CI runner very hard for its first minutes " \
          "(actions/runner-images#15553), and tests started then crawl. scan's prelaunch_simulator " \
          "neither waits for that load nor stops a simulator that hangs. " \
          "A simulator that is already running is used as it is, and stop_simulator leaves it alone."
      end

      def self.available_options
        [
          FastlaneCore::ConfigItem.new(key: :name,
                                       description: "Simulator name, for example iPhone 17",
                                       type: String),
          FastlaneCore::ConfigItem.new(key: :os_version,
                                       description: "iOS version, for example 26.5. The newest installed one when left out",
                                       type: String,
                                       optional: true),
          FastlaneCore::ConfigItem.new(key: :boot_timeout,
                                       description: "Seconds each boot command (boot, bootstatus) may take",
                                       type: Integer,
                                       default_value: 15 * 60),
          FastlaneCore::ConfigItem.new(key: :max_load,
                                       description: "Go on once the 1-minute load average is below this. " \
                                                    "Tests started at a load near 50 took 16 minutes; started near 30 they took 2",
                                       type: Integer,
                                       default_value: 30),
          FastlaneCore::ConfigItem.new(key: :load_timeout,
                                       description: "Seconds to wait for the load to drop before going on anyway",
                                       type: Integer,
                                       default_value: 12 * 60)
        ]
      end

      def self.output
        [["BOOTED_SIMULATOR_UDID", "The UDID of the simulator, only when this action booted it"]]
      end

      def self.return_value
        "The UDID of the simulator"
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
