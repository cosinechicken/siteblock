#!/bin/sh
set -eu
# macOS only. No sudo.
if [ "$(uname -s)" != Darwin ]; then
  echo "siteblock is macOS-only (LaunchAgent + Chrome policies)." >&2
  exit 1
fi

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
HOME_DIR="${HOME:?}"
BASE="$HOME_DIR/.local/share/siteblock"
BIN_DIR="$HOME_DIR/.local/bin"
AGENT_DIR="$HOME_DIR/Library/LaunchAgents"
LABEL=com.siteblock.agent
UID_NUM=$(id -u)

mkdir -p "$BASE/requests" "$BASE/extension" "$BIN_DIR" "$AGENT_DIR"
cp "$HERE/lib/siteblockd.sh" "$BASE/siteblockd.sh"
cp "$HERE/share/siteblock.pac" "$BASE/siteblock.pac"
cp "$HERE/bin/siteblock" "$BIN_DIR/siteblock"
cp "$HERE/extension/manifest.json" "$HERE/extension/background.js" "$HERE/extension/blocked.html" "$BASE/extension/"
[ -f "$HERE/share/updates.xml" ] && cp "$HERE/share/updates.xml" "$BASE/updates.xml"
[ -f "$HERE/share/siteblock.crx" ] && cp "$HERE/share/siteblock.crx" "$BASE/siteblock.crx"
VISIBLE="$HOME_DIR/siteblock-extension"
mkdir -p "$VISIBLE"
cp "$HERE/extension/manifest.json" "$HERE/extension/background.js" "$HERE/extension/blocked.html" "$VISIBLE/"
[ -f "$HERE/share/siteblock.mobileconfig" ] && cp "$HERE/share/siteblock.mobileconfig" "$HOME_DIR/siteblock.mobileconfig"
chmod 700 "$BASE/siteblockd.sh"
chmod 644 "$BASE/siteblock.pac"
chmod 755 "$BIN_DIR/siteblock"

cat > "$AGENT_DIR/$LABEL.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array>
    <string>/bin/sh</string>
    <string>$BASE/siteblockd.sh</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>5</integer>
  <key>StandardOutPath</key><string>$BASE/siteblock.log</string>
  <key>StandardErrorPath</key><string>$BASE/siteblock.log</string>
  <key>EnvironmentVariables</key><dict>
    <key>HOME</key><string>$HOME_DIR</string>
    <key>PATH</key><string>/usr/bin:/bin:/usr/sbin:/sbin</string>
  </dict>
</dict></plist>
EOF

# Drop the older per-machine agent if it is still loaded.
for old in com.brandonchen.siteblock.user "$LABEL"; do
  launchctl bootout "gui/$UID_NUM/$old" >/dev/null 2>&1 || true
done
rm -f "$AGENT_DIR/com.brandonchen.siteblock.user.plist"
launchctl bootstrap "gui/$UID_NUM" "$AGENT_DIR/$LABEL.plist"
launchctl kickstart -k "gui/$UID_NUM/$LABEL"

if ! echo ":$PATH:" | grep -q ":$BIN_DIR:" && ! grep -qs '.local/bin' "$HOME_DIR/.zshrc" 2>/dev/null; then
  printf '\n# siteblock\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$HOME_DIR/.zshrc"
  echo "Added ~/.local/bin to PATH in ~/.zshrc"
fi

echo
echo "Installed. Blocking YouTube, X, and Instagram in Chrome."
echo "  siteblock status"
echo
echo "  siteblock request-off / off / on"
