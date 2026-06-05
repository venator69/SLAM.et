#!/bin/bash
# Run this in your terminal (will prompt for sudo once), then builds in tmux.
set -euo pipefail
DEV_DIR="${DEV_DIR:-/home/slamet/Desktop/dev}"

sudo bash "${DEV_DIR}/scripts/sudo_setup.sh"
sudo usermod -aG docker "${USER}" 2>/dev/null || true

# Use sudo docker for this session if not yet in docker group
export DOCKER_HOST=
if ! docker info >/dev/null 2>&1; then
  alias docker='sudo docker'
  shopt -s expand_aliases
fi

"${DEV_DIR}/scripts/run_build_tmux.sh"
