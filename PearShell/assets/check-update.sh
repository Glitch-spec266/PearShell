#!/bin/sh
# check-update.sh: updates are installed by hand. Never goes online; prints the one line of JSON
# Settings (MacBar.qml: checkForUpdates) expects, with status "off".
v=$(head -n1 "$(dirname "$0")/../VERSION" 2>/dev/null | tr -cd '0-9A-Za-z.+-')
printf '{"status":"off","latest":"","current":"%s","url":""}\n' "$v"
