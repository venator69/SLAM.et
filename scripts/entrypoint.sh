#!/bin/bash
set -e
# shellcheck disable=SC1091
source "/opt/ros/${ROS_DISTRO}/setup.bash"
exec "$@"
