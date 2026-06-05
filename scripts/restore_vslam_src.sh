#!/bin/bash
# Restore ORB-SLAM3 src/ from https://github.com/venator69/vslam-src
set -euo pipefail

DEV_DIR="${DEV_DIR:-/home/slamet/Desktop/dev}"
ORB_DIR="${DEV_DIR}/ORB_SLAM3"
SRC_REPO="${SRC_REPO:-https://github.com/venator69/vslam-src.git}"
CLONE_DIR="${DEV_DIR}/.cache/vslam-src"
STAMP=$(date +%Y%m%d%H%M%S)
SRC_BAK="${ORB_DIR}/src.backup-${STAMP}"

if [[ ! -d "$ORB_DIR" ]]; then
  echo "ERROR: ORB_SLAM3 not found at $ORB_DIR" >&2
  exit 1
fi

mkdir -p "${DEV_DIR}/.cache"
if [[ -d "$CLONE_DIR/.git" ]]; then
  git -C "$CLONE_DIR" pull --ff-only
else
  rm -rf "$CLONE_DIR"
  git clone --depth 1 "$SRC_REPO" "$CLONE_DIR"
fi

cp -a "${ORB_DIR}/src" "$SRC_BAK"
rsync -a \
  --include='*.cc' --include='*.cpp' --include='CameraModels/***' \
  --exclude='*' \
  "${CLONE_DIR}/" "${ORB_DIR}/src/"

rm -rf "${ORB_DIR}/build" "${ORB_DIR}/lib" 2>/dev/null || true

echo "Restored from: $SRC_REPO"
echo "Backup:        $SRC_BAK"
echo "Target:        ${ORB_DIR}/src"
echo "Re-run build:  ${DEV_DIR}/scripts/run_build_tmux.sh"
