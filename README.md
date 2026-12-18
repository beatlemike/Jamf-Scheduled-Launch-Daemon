<img src="Scheduled%20Launch%20Daemon%20Icon.png" alt="Scheduled Launch Daemon" width="128">

# Jamf Scheduled Launch Daemon
![platform][platform-Jamf-shield] ![language][language-zshell-shield]

**macOS** script for use in **Jamf** that installs a Launch Daemon to run a Jamf policy trigger on a set interval.

---

## Overview

| Script | Runs a Custom Trigger | Set Interval | Runs at Load | Replaces Existing Daemon | Validates Plist |
|--------|-----------------------|--------------|--------------|--------------------------|-----------------|
| [Jamf Scheduled Launch Daemon](Jamf%20Scheduled%20Launch%20Daemon.zsh) | ✅ | ✅ | ✅ | ✅ | ✅ |

---

## Table of Contents

- [What It Does](#what-it-does)
- [Where It Looks](#where-it-looks)
- [How It Works](#how-it-works)
- [Usage](#usage)
- [Notes for Developers](#notes-for-developers)

---

## What It Does

- Creates a Launch Daemon that runs `jamf policy -trigger <trigger>`
- Runs the trigger right away and then every set number of seconds
- Unloads and replaces an existing copy of the same Launch Daemon
- Validates the plist before loading it

---

## Where It Looks

**Launch Daemon:**
```
/Library/LaunchDaemons/com.example.<name>.plist
```

**System-level paths:**
- `/usr/local/bin/jamf`
- `/bin/launchctl`
- `/usr/bin/plutil`

**Log file:**
```
~/Library/Logs/ORG/Jamf Scheduled Launch Daemon <date>.log
```
Falls back to `/Library/Logs/ORG` when no one is logged in.

---

## How It Works

1. **Check Parameters**
   - Exits if the name, trigger, or interval is blank
   - Exits if the interval isn't a whole number

2. **Unload Existing Daemon**
   - Boots out `com.example.<name>` if it's already loaded

3. **Build Launch Daemon**
   - Writes the plist with `RunAtLoad` and `StartInterval`
   - Sets the owner to `root:wheel` and permissions to `644`
   - Validates the plist with `plutil -lint`

4. **Load Launch Daemon**
   - Loads it into the system domain with `launchctl bootstrap`

---

## Usage

Intended to be deployed as a Jamf policy:

- Must be run as root
- Scope to the computers that need the scheduled trigger
- Requires a Jamf policy with a matching custom trigger

**Parameters:**

| Parameter | Variable | Description | Default |
|-----------|----------|-------------|---------|
| 4 | `daemon_name` | Launch Daemon name, used in the label `com.example.<name>` | `""` |
| 5 | `policy_trigger` | Jamf policy custom trigger to run | `""` |
| 6 | `run_interval` | How often to run the trigger, in seconds | `""` |

---

## Notes for Developers

- The label and plist name are both built from parameter 4, so running it again with the same name replaces the old daemon
- Use a name without spaces since it becomes part of the label
- `RunAtLoad` means the trigger fires as soon as the daemon loads, and again after every restart
- There's no uninstall; remove it with `launchctl bootout system <plist>` and then delete the plist

[platform-Jamf-shield]: https://img.shields.io/badge/platform-Jamf-blue
[language-zshell-shield]: https://img.shields.io/badge/language-zshell-green
