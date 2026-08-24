#!/bin/sh
set -eu
HOME_DIR="${HOME:?}"
BASE="$HOME_DIR/.local/share/siteblock"
BIN_DIR="$HOME_DIR/.local/bin"
LABEL=com.siteblock.agent
UID_NUM=$(id -u)

launchctl bootout "gui/$UID_NUM/$LABEL" >/dev/null 2>&1 || true
rm -f "$HOME_DIR/Library/LaunchAgents/$LABEL.plist" "$BIN_DIR/siteblock"
rm -rf "$BASE"

defaults delete com.google.Chrome ProxyMode >/dev/null 2>&1 || true
defaults delete com.google.Chrome ProxyPacUrl >/dev/null 2>&1 || true
defaults delete com.google.Chrome DnsOverHttpsMode >/dev/null 2>&1 || true
defaults delete com.google.Chrome BuiltInDnsClientEnabled >/dev/null 2>&1 || true
defaults delete com.google.Chrome URLBlocklist >/dev/null 2>&1 || true

echo "Uninstalled. Restart Chrome, and remove the siteblock extension in chrome://extensions."
