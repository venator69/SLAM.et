#!/bin/bash
# Build ORB-SLAM3 in a detached tmux session via Docker (sources in Desktop/dev).
set -euo pipefail

DEV_DIR="${DEV_DIR:-/home/slamet/Desktop/dev}"
SESSION="${SESSION:-orbslam3-build}"
ORB_DIR="${DEV_DIR}/ORB_SLAM3"
BUILD_LOG="${ORB_DIR}/build.log"
TMUX_LOG="${DEV_DIR}/logs/tmux-orbslam3.log"

cd "$DEV_DIR"
mkdir -p "${DEV_DIR}/logs"

docker_cmd() {
  if docker info >/dev/null 2>&1; then
    echo docker
  elif sudo -n docker info >/dev/null 2>&1; then
    echo "sudo docker"
  elif sudo docker info >/dev/null 2>&1; then
    echo "sudo docker"
  else
    echo ""
  fi
}

DOCKER=$(docker_cmd)

if ! command -v tmux >/dev/null 2>&1; then
  echo "tmux is not installed. Run: sudo bash ${DEV_DIR}/scripts/sudo_setup.sh" >&2
  exit 1
fi

"${DEV_DIR}/scripts/install_orbslam3.sh"

tmux kill-session -t "$SESSION" 2>/dev/null || true
: > "$TMUX_LOG"

if [[ -z "$DOCKER" ]]; then
  {
    echo "=== $(date -Is) ==="
    echo "ERROR: Docker is not available (permission denied)."
    echo "Run in your terminal:"
    echo "  sudo bash ${DEV_DIR}/scripts/sudo_setup.sh"
    echo "  newgrp docker"
    echo "  ${DEV_DIR}/scripts/run_build_tmux.sh"
  } | tee "$TMUX_LOG"
  exit 1
fi

BUILD_CMD=$(cat <<EOF
exec > >(tee -a '${TMUX_LOG}') 2>&1
set -e
cd '${DEV_DIR}'
echo "=== tmux build session started $(date -Is) ==="
echo 'Docker: ${DOCKER}'
echo 'Fixes: C++14, Sophus tests disabled'
echo 'Building Docker image (skipped if unchanged)...'
${DOCKER} compose build
echo 'Starting ORB-SLAM3 build in Docker...'
${DOCKER} compose run --rm dev bash /workspace/dev/scripts/build_orbslam3.sh
echo ''
echo 'Build log: ${BUILD_LOG}'
echo 'Tmux log:  ${TMUX_LOG}'
echo 'Done. Press Enter to close.'
read
EOF
)

tmux new-session -d -s "$SESSION" bash -lc "$BUILD_CMD"
echo "tmux session: $SESSION"
echo "Attach:       tmux attach -t $SESSION"
echo "Tmux log:     $TMUX_LOG"
echo "Build log:    $BUILD_LOG"
echo "Tail tmux:    tail -f '$TMUX_LOG'"
