#!/bin/bash
# Prepare TUM RGB-D folders and run ORB-SLAM3 rgbd_tum in Docker.
set -euo pipefail

DEV_DIR="${DEV_DIR:-/home/slamet/Desktop/dev}"
BAG_DIR="${BAG_DIR:-${DEV_DIR}/TUM-Datasets}"
if [[ ! -d "$BAG_DIR" ]]; then
  BAG_DIR="/media/slamet/EpsteinFile/TUM-Datasets"
fi
SUDO="${SUDO:-/usr/bin/sudo}"
if id -nG 2>/dev/null | grep -qw docker || docker info &>/dev/null 2>&1; then
  DOCKER=(docker)
else
  DOCKER=(${SUDO} docker)
fi
ORB_DIR="${DEV_DIR}/ORB_SLAM3"
DATA_DIR="${DEV_DIR}/datasets/tum"
RUN_PRESET="${RUN_PRESET:-TUM1_lc_on_mpc_off}"
SAC_FLAG="${SAC_FLAG:-}"

mkdir -p "$DATA_DIR" "${DEV_DIR}/logs"
chmod +x "${DEV_DIR}/scripts/prepare_tum_datasets.sh"
TUM_SRC="$BAG_DIR" "${DEV_DIR}/scripts/prepare_tum_datasets.sh"

docker_run() {
  "${DOCKER[@]}" compose -f "${DEV_DIR}/docker-compose.yml" run --rm \
    -v "${BAG_DIR}:/data/tum:ro" \
    -e DISPLAY="${DISPLAY:-:0}" \
    -v /tmp/.X11-unix:/tmp/.X11-unix:rw \
    dev bash -lc "
      export LD_LIBRARY_PATH=/workspace/dev/Pangolin/build:/workspace/dev/ORB_SLAM3/lib:/usr/local/lib
      if ! ldconfig -p 2>/dev/null | grep -q libepoxy; then
        apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq libepoxy0 xvfb >/dev/null
      fi
      $1
    "
}

build_rgbd_tum() {
  if [[ -x "${ORB_DIR}/Examples/RGB-D/rgbd_tum" ]]; then
    echo "[$(date -Is)] rgbd_tum already built: ${ORB_DIR}/Examples/RGB-D/rgbd_tum"
    return 0
  fi
  echo "[$(date -Is)] Building rgbd_tum executable..."
  docker_run '
    cd /workspace/dev/ORB_SLAM3/build
    make -j"$(nproc)" rgbd_tum
  '
  [[ -x "${ORB_DIR}/Examples/RGB-D/rgbd_tum" ]] || { echo "rgbd_tum build failed"; exit 1; }
}

run_sequence() {
  local name="$1"
  local preset="$2"
  local assoc_rel="$3"
  local seq_dir="${DATA_DIR}/${name}"
  local assoc="${ORB_DIR}/${assoc_rel}"
  local yaml="${ORB_DIR}/Examples/RGB-D/presets/${preset}.yaml"
  local vocab="${ORB_DIR}/Vocabulary/ORBvoc.txt"

  [[ -d "$seq_dir" ]] || { echo "Missing sequence dir: ${seq_dir}"; exit 1; }
  [[ -f "$assoc" ]] || { echo "Missing association file: ${assoc}"; exit 1; }
  [[ -f "$yaml" ]] || { echo "Missing preset: ${yaml}"; exit 1; }
  [[ -f "$vocab" ]] || { echo "Missing vocabulary: ${vocab}"; exit 1; }

  local log_name="orbslam3-${name}-${preset}${SAC_FLAG:+-sac}"
  echo "[$(date -Is)] Running ORB-SLAM3 on ${name} preset=${preset} (log: logs/${log_name}.log)"
  docker_run "
    cd /workspace/dev/ORB_SLAM3
    export QT_QPA_PLATFORM=offscreen
    command -v xvfb-run >/dev/null && XCMD='xvfb-run -a' || XCMD=
    \$XCMD ./Examples/RGB-D/rgbd_tum \
      Vocabulary/ORBvoc.txt \
      Examples/RGB-D/presets/${preset}.yaml \
      /workspace/dev/datasets/tum/${name} \
      ${assoc_rel} \
      ${SAC_FLAG} \
      2>&1 | tee /workspace/dev/logs/${log_name}.log
    ls -la CameraTrajectory.txt KeyFrameTrajectory.txt 2>/dev/null || true
  "
  if [[ -f "${ORB_DIR}/CameraTrajectory.txt" ]]; then
    cp -a "${ORB_DIR}/CameraTrajectory.txt" "${DEV_DIR}/logs/CameraTrajectory-${log_name}.txt"
    cp -a "${ORB_DIR}/KeyFrameTrajectory.txt" "${DEV_DIR}/logs/KeyFrameTrajectory-${log_name}.txt" 2>/dev/null || true
    echo "Trajectories saved under ${DEV_DIR}/logs/"
  fi
}

echo "[$(date -Is)] Building rgbd_tum if needed."
build_rgbd_tum

preset_suffix="${RUN_PRESET#TUM1_}"
preset_suffix="${preset_suffix#TUM2_}"

# Freiburg 1 room (TUM1 camera) and Freiburg 2 large with loop (TUM2 camera).
run_sequence fr1_room "TUM1_${preset_suffix}" "Examples/RGB-D/associations/fr1_room.txt"
run_sequence fr2_large "TUM2_${preset_suffix}" "Examples/RGB-D/associations/fr2_large_with_loop.txt"

echo "Done."
