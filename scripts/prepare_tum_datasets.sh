#!/bin/bash
# Symlink extracted TUM RGB-D folders into datasets/tum/ for ORB-SLAM3 inference.
set -euo pipefail

DEV_DIR="${DEV_DIR:-/home/slamet/Desktop/dev}"
TUM_SRC="${TUM_SRC:-${DEV_DIR}/TUM-Datasets}"
DATA_DIR="${DEV_DIR}/datasets/tum"
ASSOC_DIR="${DEV_DIR}/ORB_SLAM3/Examples/RGB-D/associations"

mkdir -p "$DATA_DIR" "$ASSOC_DIR"

link_dataset() {
  local src_name="$1"
  local dst_name="$2"
  local src="${TUM_SRC}/${src_name}"
  local dst="${DATA_DIR}/${dst_name}"
  if [[ ! -d "$src" ]]; then
    echo "Missing extracted dataset: $src"
    return 1
  fi
  # Use a path relative to DATA_DIR so symlinks resolve inside Docker
  # (/workspace/dev) as well as on the host (/home/.../dev).
  local rel_target
  rel_target="$(python3 -c "import os, sys; print(os.path.relpath(sys.argv[1], sys.argv[2]))" "$src" "$DATA_DIR")"
  ln -sfn "$rel_target" "$dst"
  echo "Linked $dst -> $rel_target (target: $src)"
}

ensure_fr2_associations() {
  local assoc="${ASSOC_DIR}/fr2_large_with_loop.txt"
  if [[ -f "$assoc" ]]; then
    return 0
  fi
  local base="${TUM_SRC}/rgbd_dataset_freiburg2_large_with_loop"
  [[ -f "${base}/rgb.txt" && -f "${base}/depth.txt" ]] || {
    echo "Need rgb.txt and depth.txt under ${base}"
    return 1
  }
  python3 - "$base" "$assoc" <<'PY'
import sys
from pathlib import Path

def read_list(path):
    d = {}
    for line in Path(path).read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        d[parts[0]] = parts[1]
    return d

def associate(rgb_path, depth_path, out_path, max_diff=0.02):
    rgb = read_list(rgb_path)
    depth = read_list(depth_path)
    depth_ts = sorted((float(t), t) for t in depth)
    depth_floats = [x[0] for x in depth_ts]
    depth_keys = [x[1] for x in depth_ts]
    j = 0
    with open(out_path, "w") as f:
        for rt in sorted(rgb, key=float):
            t = float(rt)
            while j < len(depth_floats) and depth_floats[j] < t - max_diff:
                j += 1
            best_i = None
            best_dt = max_diff
            for k in range(j, min(j + 32, len(depth_floats))):
                dt = abs(depth_floats[k] - t)
                if dt <= best_dt:
                    best_dt = dt
                    best_i = k
            if best_i is None:
                continue
            dk = depth_keys[best_i]
            f.write(f"{rt} {rgb[rt]} {dk} {depth[dk]}\n")

base = Path(sys.argv[1])
out = Path(sys.argv[2])
associate(base / "rgb.txt", base / "depth.txt", out)
print(f"Wrote associations: {out}")
PY
}

link_dataset rgbd_dataset_freiburg1_room fr1_room
link_dataset rgbd_dataset_freiburg2_large_with_loop fr2_large
ensure_fr2_associations

echo "TUM inference datasets ready under ${DATA_DIR}:"
echo "  fr1_room  -> associations: Examples/RGB-D/associations/fr1_room.txt (TUM1 presets)"
echo "  fr2_large -> associations: Examples/RGB-D/associations/fr2_large_with_loop.txt (TUM2 presets)"
