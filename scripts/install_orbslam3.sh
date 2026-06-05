#!/bin/bash
# Ensure ORB-SLAM3 is present under Desktop/dev (not on external SSD).
set -euo pipefail

DEV_DIR="${DEV_DIR:-/home/slamet/Desktop/dev}"
DEST="${DEV_DIR}/ORB_SLAM3"

mkdir -p "$DEV_DIR"

if [[ -d "$DEST/.git" ]]; then
  echo "ORB_SLAM3 already at: $DEST"
  git -C "$DEST" status -sb | head -3
else
  echo "Cloning ORB_SLAM3 to: $DEST"
  git clone --depth 1 https://github.com/UZ-SLAMLab/ORB_SLAM3.git "$DEST"
fi

chmod +x "$DEST/build.sh" "$DEST/build_ros.sh" 2>/dev/null || true
echo "ORB-SLAM3 ready at: $DEST"
