#!/bin/bash
# One-time host setup (run in your terminal; will prompt for sudo password).
set -euo pipefail

apt-get update
apt-get install -y tmux
usermod -aG docker "${SUDO_USER:-$USER}"
echo ""
echo "Done. Log out and back in (or run: newgrp docker)"
echo "Then: /home/slamet/Desktop/dev/scripts/run_build_tmux.sh"
