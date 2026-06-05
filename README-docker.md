# SLAM dev (Docker + ROS 2 Jazzy)

Containerized development environment with ROS 2 Jazzy and ORB-SLAM3 build tooling. **ORB-SLAM3 lives and builds under `Desktop/dev/ORB_SLAM3`** (not on external drives).

## Quick start

```bash
cd /home/slamet/Desktop/dev
chmod +x scripts/*.sh
./scripts/run_build_tmux.sh          # ensure clone, build image, start build in tmux
tmux attach -t orbslam3-build        # watch build progress
```

## Manual steps

```bash
./scripts/install_orbslam3.sh
sudo docker compose build
sudo docker compose run --rm dev bash /workspace/dev/scripts/build_orbslam3.sh
```

Interactive shell:

```bash
sudo docker compose run --rm dev
source /opt/ros/jazzy/setup.bash
cd /workspace/dev/ORB_SLAM3
```

## Paths

| Host | Container |
|------|-----------|
| `Desktop/dev` | `/workspace/dev` |
| `Desktop/dev/ORB_SLAM3` | `/workspace/dev/ORB_SLAM3` |

Build log: `Desktop/dev/ORB_SLAM3/build.log`

## TUM RGB-D inference

Inference runs use two standard TUM sequences:

| Sequence | Dataset path | Preset prefix | Association file |
|----------|--------------|---------------|------------------|
| Freiburg 1 room | `datasets/tum/fr1_room` | `TUM1_*` | `Examples/RGB-D/associations/fr1_room.txt` |
| Freiburg 2 large (with loop) | `datasets/tum/fr2_large` | `TUM2_*` | `Examples/RGB-D/associations/fr2_large_with_loop.txt` |

Extracted archives should live under `TUM-Datasets/` (or set `TUM_SRC` / `BAG_DIR`).

### Prepare datasets

```bash
cd /home/slamet/Desktop/dev
./scripts/prepare_tum_datasets.sh
```

This symlinks `rgbd_dataset_freiburg1_room` and `rgbd_dataset_freiburg2_large_with_loop` into `datasets/tum/` and builds the Freiburg 2 association file if needed. Symlinks use **relative** paths so they resolve inside Docker (`/workspace/dev`).

If you see `can't open/read file` for images, re-run `./scripts/prepare_tum_datasets.sh` (absolute symlinks break across the container bind mount).

### Run both sequences (batch)

```bash
cd /home/slamet/Desktop/dev
RUN_PRESET=lc_on_mpc_off ./scripts/run_tum_rgbd.sh          # vanilla + loop closure
RUN_PRESET=lc_off_mpc_on SAC_FLAG=--enable-sac ./scripts/run_tum_rgbd.sh
```

`RUN_PRESET` is the suffix shared by `TUM1_<preset>` and `TUM2_<preset>` (e.g. `lc_on_mpc_on`).

### Run modes (single sequence)

Preset YAML files: `ORB_SLAM3/Examples/RGB-D/presets/`

| Mode | Preset suffix | SAC |
|------|---------------|-----|
| No loop closure | `lc_off_mpc_off` | — |
| With loop closure | `lc_on_mpc_off` | — |
| No LC + MPC | `lc_off_mpc_on` | — |
| No LC + MPC + SAC | `lc_off_mpc_on` | `--enable-sac` |
| LC + MPC | `lc_on_mpc_on` | — |
| LC + MPC + SAC | `lc_on_mpc_on` | `--enable-sac` |

- **Loop closure**: `loopClosing: 0` or `1` in the preset YAML.
- **MPC stabilizer**: `DriftStabilizer.enable: 0` or `1` in the preset YAML.
- **SAC**: off by default; pass `--enable-sac` on the `rgbd_tum` command line.

Outputs: `ORB_SLAM3/CameraTrajectory.txt`, `ORB_SLAM3/logs/drift_runtime_log.csv` (when CSV logging is on).

Use `sudo docker compose` instead of `docker compose` if your user is not in the `docker` group.

## Push image to GitHub (SLAM.et)

Published image: `ghcr.io/venator69/slam.et:jazzy`  
Repository: [venator69/SLAM.et](https://github.com/venator69/SLAM.et)

```bash
cd /home/slamet/Desktop/dev
chmod +x scripts/push_docker.sh
export GHCR_TOKEN=<github-pat-with-write:packages>
./scripts/push_docker.sh
```

Optional overrides: `TAG=latest`, `REGISTRY_IMAGE`, `GHCR_USER`. Skip login if already authenticated: `./scripts/push_docker.sh --no-login`.

Pull on another machine:

```bash
docker pull ghcr.io/venator69/slam.et:jazzy
```

**Freiburg 1 room** — set `SEQ`, `PRESET`, and `ASSOC` as below.  
**Freiburg 2 large** — use `SEQ=/workspace/dev/datasets/tum/fr2_large`, `PRESET=Examples/RGB-D/presets/TUM2_lc_...`, and `ASSOC=Examples/RGB-D/associations/fr2_large_with_loop.txt`.

### 1. Without loop closure (Freiburg 1 room)

```bash
cd /home/slamet/Desktop/dev
docker compose run --rm dev bash -lc '
  export LD_LIBRARY_PATH=/workspace/dev/Pangolin/build:/workspace/dev/ORB_SLAM3/lib:/usr/local/lib
  apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq libepoxy0 xvfb >/dev/null 2>&1 || true
  cd /workspace/dev/ORB_SLAM3
  export QT_QPA_PLATFORM=offscreen
  SEQ=/workspace/dev/datasets/tum/fr1_room
  PRESET=Examples/RGB-D/presets/TUM1_lc_off_mpc_off.yaml
  ASSOC=Examples/RGB-D/associations/fr1_room.txt
  xvfb-run -a ./Examples/RGB-D/rgbd_tum \
    Vocabulary/ORBvoc.txt "$PRESET" "$SEQ" "$ASSOC" \
    2>&1 | tee /workspace/dev/logs/fr1_room-lc-off.log
'
```

### 2. With loop closure (Freiburg 1 room)

```bash
cd /home/slamet/Desktop/dev
docker compose run --rm dev bash -lc '
  export LD_LIBRARY_PATH=/workspace/dev/Pangolin/build:/workspace/dev/ORB_SLAM3/lib:/usr/local/lib
  apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq libepoxy0 xvfb >/dev/null 2>&1 || true
  cd /workspace/dev/ORB_SLAM3
  export QT_QPA_PLATFORM=offscreen
  SEQ=/workspace/dev/datasets/tum/fr1_room
  PRESET=Examples/RGB-D/presets/TUM1_lc_on_mpc_off.yaml
  ASSOC=Examples/RGB-D/associations/fr1_room.txt
  xvfb-run -a ./Examples/RGB-D/rgbd_tum \
    Vocabulary/ORBvoc.txt "$PRESET" "$SEQ" "$ASSOC" \
    2>&1 | tee /workspace/dev/logs/fr1_room-lc-on.log
'
```

### 3. Without loop closure + MPC (Freiburg 1 room)

```bash
cd /home/slamet/Desktop/dev
docker compose run --rm dev bash -lc '
  export LD_LIBRARY_PATH=/workspace/dev/Pangolin/build:/workspace/dev/ORB_SLAM3/lib:/usr/local/lib
  apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq libepoxy0 xvfb >/dev/null 2>&1 || true
  cd /workspace/dev/ORB_SLAM3
  export QT_QPA_PLATFORM=offscreen
  SEQ=/workspace/dev/datasets/tum/fr1_room
  PRESET=Examples/RGB-D/presets/TUM1_lc_off_mpc_on.yaml
  ASSOC=Examples/RGB-D/associations/fr1_room.txt
  xvfb-run -a ./Examples/RGB-D/rgbd_tum \
    Vocabulary/ORBvoc.txt "$PRESET" "$SEQ" "$ASSOC" \
    2>&1 | tee /workspace/dev/logs/fr1_room-lc-off-mpc.log
'
```

### 4. Without loop closure + MPC + SAC (Freiburg 1 room)

```bash
cd /home/slamet/Desktop/dev
docker compose run --rm dev bash -lc '
  export LD_LIBRARY_PATH=/workspace/dev/Pangolin/build:/workspace/dev/ORB_SLAM3/lib:/usr/local/lib
  apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq libepoxy0 xvfb >/dev/null 2>&1 || true
  cd /workspace/dev/ORB_SLAM3
  export QT_QPA_PLATFORM=offscreen
  SEQ=/workspace/dev/datasets/tum/fr1_room
  PRESET=Examples/RGB-D/presets/TUM1_lc_off_mpc_on.yaml
  ASSOC=Examples/RGB-D/associations/fr1_room.txt
  xvfb-run -a ./Examples/RGB-D/rgbd_tum \
    Vocabulary/ORBvoc.txt "$PRESET" "$SEQ" "$ASSOC" \
    --enable-sac \
    2>&1 | tee /workspace/dev/logs/fr1_room-lc-off-mpc-sac.log
'
```

### 5. With loop closure + MPC (Freiburg 1 room)

```bash
cd /home/slamet/Desktop/dev
docker compose run --rm dev bash -lc '
  export LD_LIBRARY_PATH=/workspace/dev/Pangolin/build:/workspace/dev/ORB_SLAM3/lib:/usr/local/lib
  apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq libepoxy0 xvfb >/dev/null 2>&1 || true
  cd /workspace/dev/ORB_SLAM3
  export QT_QPA_PLATFORM=offscreen
  SEQ=/workspace/dev/datasets/tum/fr1_room
  PRESET=Examples/RGB-D/presets/TUM1_lc_on_mpc_on.yaml
  ASSOC=Examples/RGB-D/associations/fr1_room.txt
  xvfb-run -a ./Examples/RGB-D/rgbd_tum \
    Vocabulary/ORBvoc.txt "$PRESET" "$SEQ" "$ASSOC" \
    2>&1 | tee /workspace/dev/logs/fr1_room-lc-on-mpc.log
'
```

### 6. With loop closure + MPC + SAC (Freiburg 1 room)

```bash
cd /home/slamet/Desktop/dev
docker compose run --rm dev bash -lc '
  export LD_LIBRARY_PATH=/workspace/dev/Pangolin/build:/workspace/dev/ORB_SLAM3/lib:/usr/local/lib
  apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq libepoxy0 xvfb >/dev/null 2>&1 || true
  cd /workspace/dev/ORB_SLAM3
  export QT_QPA_PLATFORM=offscreen
  SEQ=/workspace/dev/datasets/tum/fr1_room
  PRESET=Examples/RGB-D/presets/TUM1_lc_on_mpc_on.yaml
  ASSOC=Examples/RGB-D/associations/fr1_room.txt
  xvfb-run -a ./Examples/RGB-D/rgbd_tum \
    Vocabulary/ORBvoc.txt "$PRESET" "$SEQ" "$ASSOC" \
    --enable-sac \
    2>&1 | tee /workspace/dev/logs/fr1_room-lc-on-mpc-sac.log
'
```

### Freiburg 2 large example (loop closure + MPC)

Same six modes as above; swap sequence, preset prefix, and association file:

```bash
cd /home/slamet/Desktop/dev
docker compose run --rm dev bash -lc '
  export LD_LIBRARY_PATH=/workspace/dev/Pangolin/build:/workspace/dev/ORB_SLAM3/lib:/usr/local/lib
  apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq libepoxy0 xvfb >/dev/null 2>&1 || true
  cd /workspace/dev/ORB_SLAM3
  export QT_QPA_PLATFORM=offscreen
  SEQ=/workspace/dev/datasets/tum/fr2_large
  PRESET=Examples/RGB-D/presets/TUM2_lc_on_mpc_on.yaml
  ASSOC=Examples/RGB-D/associations/fr2_large_with_loop.txt
  xvfb-run -a ./Examples/RGB-D/rgbd_tum \
    Vocabulary/ORBvoc.txt "$PRESET" "$SEQ" "$ASSOC" \
    2>&1 | tee /workspace/dev/logs/fr2_large-lc-on-mpc.log
'
```
