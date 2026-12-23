#!/bin/zsh
# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.
#set -x

############################################################################################
##
## Script to create the Dock configuration marker for an existing Mac user
## without changing the Mac Dock
##
############################################################################################

## Scripts are not supported under any Microsoft standard support program or service. The scripts are provided AS IS without warranty of any kind.
## Microsoft disclaims all implied warranties including, without limitation, any implied warranties of merchantability or of fitness for a
## particular purpose. The entire risk arising out of the use or performance of the scripts and documentation remains with you. In no event shall
## Microsoft, its authors, or anyone else involved in the creation, production, or delivery of the scripts be liable for any damages whatsoever
## (including, without limitation, damages for loss of business profits, business interruption, loss of business information, or other pecuniary
## loss) arising out of the use of or inability to use the sample scripts or documentation, even if Microsoft has been advised of the possibility
## of such damages.

# Define variables
appname="DockConfiguredMarker"                                                                  # The name of our script
abmcheck=true                                                                                   # Execute this script if this device is ABM managed
logandmetadir="/Library/Logs/Microsoft/IntuneScripts/$appname"                                  # The location of our logs
log="$logandmetadir/$appname.log"                                                               # The location of the script log file

# Check if the script is running as root
if [[ "$EUID" -ne 0 ]]; then
    echo "$(/bin/date) | This script must run as root"
    exit 1
fi

# Create log directory if it doesn't exist
if [[ ! -d "$logandmetadir" ]]; then
    echo "$(/bin/date) | Creating log directory - $logandmetadir"
    mkdir -p "$logandmetadir" || exit 1
else
    echo "$(/bin/date) | Log directory already exists - $logandmetadir"
fi

# Create the marker for the identified console user.
# Return 0 when the marker already exists or is successfully created.
# Return 1 when the user's home directory or marker cannot be accessed.
create_dock_configured_marker() {

    # Current User home folder - do it this way in case the folder isn't in /Users
    # Query the local directory service instead of assuming /Users/<username>.
    local home_record
    if ! home_record=$(dscl . -read "/Users/${currentUser}" NFSHomeDirectory); then
        echo "$(date) | Failed to determine home folder for $currentUser"
        return 1
    fi

    # Remove the directory-service attribute name while preserving spaces in the path.
    userHome=$(echo "$home_record" | sed 's/^NFSHomeDirectory: //')

    # Require a valid absolute home path and an existing Preferences directory.
    # Do not create a new home or Preferences directory if user detection failed.
    if [[ "$userHome" != /* || ! -d "${userHome}/Library/Preferences" ]]; then
        echo "$(date) | Preferences directory not found for $currentUser"
        return 1
    fi

    # Path to marker file
    # Use the same user-specific marker path as the main Dock configuration script.
    # The leading dot makes this an ordinary hidden marker file.
    dockConfiguredMarker="${userHome}/Library/Preferences/.dockconfigured"

    # Check if the marker file already exists
    # Leave existing marker files untouched, including their timestamps.
    # This makes the script safe to rerun without changing an existing marker.
    if [[ -f "$dockConfiguredMarker" ]]; then
        echo "$(date) | Dock marker already exists - $dockConfiguredMarker"
        return 0
    fi

    # Create marker file without changing the Dock
    echo "$(date) | Creating Dock marker - $dockConfiguredMarker"

    # Create the empty file as the console user, rather than as root.
    # Verify that the file exists before reporting success.
    if /usr/bin/sudo -u "$currentUser" /usr/bin/touch "$dockConfiguredMarker" && [[ -f "$dockConfiguredMarker" ]]; then
        echo "$(date) | Dock marker successfully created for $currentUser"
        return 0
    else
        echo "$(date) | Failed to create Dock marker for $currentUser"
        return 1
    fi
}

# Start logging
exec &> >(tee -a "$log")

# Begin Script Body
echo ""
echo "##############################################################"
echo "# $(/bin/date) | Starting running of script $appname"
echo "##############################################################"
echo ""

# Is this a ABM DEP device?
if [ "$abmcheck" = true ]; then
  echo "$(date) | Checking MDM Profile Type"
  profiles status -type enrollment | grep "Enrolled via DEP: Yes"
  if [[ ! $? == 0 ]]; then
    echo "$(date) | This device is not ABM managed"
    exit 0;
  else
    echo "$(date) | Device is ABM Managed"
  fi
fi

# Identify the logged in user
currentUser=$(scutil <<< "show State:/Users/ConsoleUser" | awk '/Name :/ { print $3; exit }')

if [[ -z "$currentUser" || "$currentUser" == "loginwindow" || "$currentUser" == "_mbsetupuser" || "$currentUser" == "root" ]]; then
    echo "$(date) | No eligible logged in user. Unable to create user-specific Dock marker"
    exit 1
fi

# Create the Dock configuration marker
echo "$(date) | Creating Dock configuration marker"
create_dock_configured_marker
exit $?