#!/bin/bash
# Build and push the dev image to GitHub Container Registry for SLAM.et.
set -euo pipefail

DEV_DIR="${DEV_DIR:-/home/slamet/Desktop/dev}"
GITHUB_REPO="${GITHUB_REPO:-https://github.com/venator69/SLAM.et.git}"
REGISTRY_IMAGE="${REGISTRY_IMAGE:-ghcr.io/venator69/slam.et}"
LOCAL_IMAGE="${LOCAL_IMAGE:-slam-dev:jazzy}"
TAG="${TAG:-jazzy}"
GHCR_USER="${GHCR_USER:-venator69}"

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

usage() {
  cat <<EOF
Usage: $(basename "$0") [--no-login]

Build the local image and push it to GitHub Container Registry.

  Registry:  ${REGISTRY_IMAGE}:${TAG}
  GitHub:    ${GITHUB_REPO}

Environment:
  GHCR_TOKEN or GITHUB_TOKEN   GitHub PAT with write:packages (for docker login)
  TAG                          Image tag (default: jazzy)
  REGISTRY_IMAGE               GHCR image name (default: ghcr.io/venator69/slam.et)
  LOCAL_IMAGE                  Local tag to push (default: slam-dev:jazzy)
  GHCR_USER                    GitHub username for login (default: venator69)

Example:
  export GHCR_TOKEN=<github-pat>
  ${DEV_DIR}/scripts/push_docker.sh
EOF
}

NO_LOGIN=0
if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi
if [[ "${1:-}" == "--no-login" ]]; then
  NO_LOGIN=1
fi

DOCKER=$(docker_cmd)
if [[ -z "$DOCKER" ]]; then
  echo "ERROR: Docker is not available." >&2
  echo "Run: sudo bash ${DEV_DIR}/scripts/sudo_setup.sh" >&2
  exit 1
fi

cd "$DEV_DIR"

echo "Building ${LOCAL_IMAGE}..."
$DOCKER compose build

REMOTE_IMAGE="${REGISTRY_IMAGE}:${TAG}"
echo "Tagging ${LOCAL_IMAGE} -> ${REMOTE_IMAGE}"
$DOCKER tag "${LOCAL_IMAGE}" "${REMOTE_IMAGE}"

if [[ "$NO_LOGIN" -eq 0 ]]; then
  TOKEN="${GHCR_TOKEN:-${GITHUB_TOKEN:-}}"
  if [[ -z "$TOKEN" ]]; then
    echo "ERROR: Set GHCR_TOKEN or GITHUB_TOKEN (PAT with write:packages), or pass --no-login." >&2
    exit 1
  fi
  echo "Logging in to ghcr.io as ${GHCR_USER}..."
  echo "$TOKEN" | $DOCKER login ghcr.io -u "$GHCR_USER" --password-stdin
fi

echo "Pushing ${REMOTE_IMAGE}..."
$DOCKER push "${REMOTE_IMAGE}"

echo ""
echo "Pushed:  ${REMOTE_IMAGE}"
echo "Repo:    ${GITHUB_REPO}"
echo "Pull:    docker pull ${REMOTE_IMAGE}"
