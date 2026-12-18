#!/bin/zsh --no-rcs

####################################################################################################
#
# Jamf Scheduled Launch Daemon
#
####################################################################################################
#
# Description
#
#   Installs and loads a Launch Daemon that runs a Jamf policy trigger on a set interval
#
####################################################################################################
#
# HISTORY
#
#   Version 1.0.0, 12.17.2026, Mike Fredette (@beatlemike)
#
####################################################################################################

####################################################################################################
#
# Global Variables
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Jamf Parameters
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

daemon_name="${4:-""}"                  # Parameter 4: Launch Daemon name (eg: jamfcheckin)
policy_trigger="${5:-""}"               # Parameter 5: Jamf policy custom trigger (eg: checkin)
run_interval="${6:-""}"                 # Parameter 6: Run interval in seconds (eg: 3600)

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Launch Daemon
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Build the label and plist path from the daemon name
daemon_label="com.example.$daemon_name"
plist_file="/Library/LaunchDaemons/$daemon_label.plist"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the logged in user and their home folder
logged_in_user=$(/usr/bin/stat -f %Su /dev/console)
user_home=$(/usr/bin/dscl . -read "/Users/$logged_in_user" NFSHomeDirectory | /usr/bin/awk '{print $2}')

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Use the user's Logs folder if someone's logged in, otherwise the system Logs folder
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	log_dir="/Library/Logs/ORG"
else
	log_dir="$user_home/Library/Logs/ORG"
fi
log_name="Jamf Scheduled Launch Daemon $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
logfile="$log_dir/$log_name"

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal
logMe() {
	local msg="$1"
	local notimestamp="$2"

	if [[ -z "$msg" || -n "$notimestamp" ]]; then
		echo "$msg"
		[[ -n "$logfile" ]] && echo "$msg" >> "$logfile"
		return
	fi

	local ts
	ts=$(date "+%b %e %T")

	echo "$ts $msg"
	[[ -n "$logfile" ]] && echo "$ts $msg" >> "$logfile"
}

# Logs a success message
logSuccess() {
	logMe "✅ $1"
}

# Logs a warning message
logWarn() {
	logMe "⚠️ $1"
}

# Logs an error message
logError() {
	logMe "❌ $1"
}

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Jamf Scheduled Launch Daemon Complete" "banner"
	else
		logMe " ❌ Jamf Scheduled Launch Daemon Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Launch Daemon
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Boots out the Launch Daemon if it's already loaded
unloadDaemon() {
	if /bin/launchctl print "system/$daemon_label" &>/dev/null; then
		/bin/launchctl bootout system "$plist_file" 2>/dev/null
		logWarn "Unloaded existing $daemon_label"
	fi
}

# Writes the Launch Daemon plist and sets its owner and permissions
writeDaemon() {
	/bin/cat > "$plist_file" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$daemon_label</string>
	<key>ProgramArguments</key>
	<array>
		<string>/usr/local/bin/jamf</string>
		<string>policy</string>
		<string>-trigger</string>
		<string>$policy_trigger</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>StartInterval</key>
	<integer>$run_interval</integer>
</dict>
</plist>
EOF

	# Launch Daemons have to be owned by root with 644 or launchd ignores them
	/usr/sbin/chown root:wheel "$plist_file"
	/bin/chmod 644 "$plist_file"
}

# Loads the Launch Daemon into the system domain
loadDaemon() {
	/bin/launchctl bootstrap system "$plist_file"
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

/bin/mkdir -p "$log_dir"
[[ "$log_dir" == "$user_home"* ]] && /usr/sbin/chown -R "$logged_in_user" "$log_dir"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Begin Log
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "================================================================" "banner"
logMe " Jamf Scheduled Launch Daemon" "banner"
logMe "================================================================" "banner"
logMe ""

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Check Parameters
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Check Parameters" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Bail if any parameter is blank
if [[ -z "$daemon_name" || -z "$policy_trigger" || -z "$run_interval" ]]; then
	logError "Missing a parameter (name: '$daemon_name', trigger: '$policy_trigger', interval: '$run_interval')"
	exitScript 1
fi

# Bail if the interval isn't a whole number
if [[ ! "$run_interval" =~ ^[0-9]+$ ]]; then
	logError "Interval must be a number of seconds, got '$run_interval'"
	exitScript 1
fi

logSuccess "Label: $daemon_label"
logSuccess "Trigger: $policy_trigger"
logSuccess "Interval: $run_interval seconds"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Build Launch Daemon
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Build Launch Daemon" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Clear out the old one before we overwrite it
unloadDaemon

# Write the new plist
writeDaemon
logSuccess "Wrote $plist_file"

# Make sure launchd will actually be able to read it
if ! /usr/bin/plutil -lint "$plist_file" &>/dev/null; then
	logError "Plist failed validation"
	exitScript 1
fi
logSuccess "Plist passed validation"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Load Launch Daemon
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Load Launch Daemon" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Hand it to launchd
if ! loadDaemon; then
	logError "Failed to load $daemon_label"
	exitScript 1
fi
logSuccess "Loaded $daemon_label, running '$policy_trigger' every $run_interval seconds"

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0
