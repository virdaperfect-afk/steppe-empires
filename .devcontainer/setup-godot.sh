#!/usr/bin/env bash
set -euo pipefail

GODOT_VERSION="4.3"
GODOT_ARCHIVE="Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"
GODOT_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/${GODOT_ARCHIVE}"

sudo apt-get update
sudo apt-get install -y --no-install-recommends curl unzip xvfb libgl1 libx11-6 libxcursor1 libxinerama1 libxrandr2 libxi6
# Ubuntu 24.04 renamed the ALSA runtime package to libasound2t64.
if apt-cache show libasound2t64 >/dev/null 2>&1; then
  sudo apt-get install -y --no-install-recommends libasound2t64
else
  sudo apt-get install -y --no-install-recommends libasound2
fi

curl -fsSL "${GODOT_URL}" -o "/tmp/${GODOT_ARCHIVE}"
mkdir -p /tmp/godot
unzip -o "/tmp/${GODOT_ARCHIVE}" -d /tmp/godot
sudo install -m 0755 "/tmp/godot/Godot_v${GODOT_VERSION}-stable_linux.x86_64" /usr/local/bin/godot
rm -rf /tmp/godot "/tmp/${GODOT_ARCHIVE}"

godot --version
