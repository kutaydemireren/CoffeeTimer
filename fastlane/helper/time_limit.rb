# macOS has no `timeout` command. This prefix makes the system kill the command
# that follows it (SIGALRM) when it runs longer than the limit: an alarm set
# before exec stays set for the new program.
module TimeLimit
  def self.prefix(seconds)
    ["perl", "-e", "alarm shift; exec @ARGV or die $!", seconds.to_i.to_s]
  end
end
