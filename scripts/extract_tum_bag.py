#!/usr/bin/env python3
"""Extract TUM RGB-D ROS1 .bag to rgb/, depth/, and associations.txt for ORB-SLAM3."""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import cv2
import numpy as np
from rosbags.rosbag1 import Reader
from rosbags.typesys import Stores, get_typestore

RGB_TOPIC = "/camera/rgb/image_color"
DEPTH_TOPIC = "/camera/depth/image"


def stamp_to_str(stamp) -> str:
    sec = getattr(stamp, "sec", getattr(stamp, "secs", 0))
    nanosec = getattr(stamp, "nanosec", getattr(stamp, "nsecs", 0))
    return f"{sec}.{int(nanosec):09d}"


def image_to_cv2(msg) -> np.ndarray:
    h, w = msg.height, msg.width
    enc = (msg.encoding or "").upper()
    if enc == "32FC1" or len(msg.data) == h * w * 4:
        arr = np.frombuffer(msg.data, dtype=np.float32)
        if msg.step and msg.step != w * 4:
            row = msg.step // 4
            arr = arr.reshape((h, row))[:, :w]
        else:
            arr = arr.reshape((h, w))
        return arr
    data = np.frombuffer(msg.data, dtype=np.uint8)
    if enc in ("RGB8", "BGR8"):
        if msg.step and msg.step != w * 3:
            row = msg.step
            img = data.reshape((h, row))[:, : w * 3].reshape((h, w, 3))
        else:
            img = data.reshape((h, w, 3))
        if enc == "RGB8":
            img = cv2.cvtColor(img, cv2.COLOR_RGB2BGR)
        return img
    if enc == "MONO8":
        return data.reshape((h, w))
    if enc in ("16UC1", "MONO16"):
        if msg.step and msg.step != w * 2:
            row = msg.step // 2
            return data.view(np.uint16).reshape((h, row))[:, :w]
        return data.view(np.uint16).reshape((h, w))
    raise ValueError(f"Unsupported encoding: {msg.encoding} (h={h} w={w} bytes={len(msg.data)})")


def write_associations(
    rgb_msgs: dict[str, Path],
    depth_msgs: dict[str, Path],
    assoc_path: Path,
    max_diff: float = 0.02,
) -> int:
    """Match RGB and depth by nearest timestamp (TUM association style)."""
    depth_ts = sorted((float(t), t) for t in depth_msgs)
    if not depth_ts or not rgb_msgs:
        return 0

    pairs = 0
    j = 0
    depth_floats = [x[0] for x in depth_ts]
    depth_keys = [x[1] for x in depth_ts]

    with assoc_path.open("w") as f:
        for rt in sorted(rgb_msgs, key=float):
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
            dt = depth_keys[best_i]
            f.write(f"{rt} rgb/{rt}.png {dt} depth/{dt}.png\n")
            pairs += 1

    return pairs


def depth_to_tum_png(depth: np.ndarray) -> np.ndarray:
    if depth.dtype == np.float32:
        depth_mm = np.clip(depth * 5000.0, 0, 65535).astype(np.uint16)
    else:
        depth_mm = depth.astype(np.uint16)
    return depth_mm


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("bag", type=Path, nargs="?")
    parser.add_argument("out_dir", type=Path)
    parser.add_argument("--max-frames", type=int, default=0, help="0 = all frames")
    parser.add_argument(
        "--associations-only",
        action="store_true",
        help="Rebuild associations.txt from existing rgb/ and depth/ folders",
    )
    args = parser.parse_args()

    out = args.out_dir
    rgb_dir = out / "rgb"
    depth_dir = out / "depth"
    rgb_dir.mkdir(parents=True, exist_ok=True)
    depth_dir.mkdir(parents=True, exist_ok=True)

    if args.associations_only:
        if args.bag is None:
            args.bag = Path(".")
        rgb_msgs = {p.stem: p for p in rgb_dir.glob("*.png")}
        depth_msgs = {p.stem: p for p in depth_dir.glob("*.png")}
        assoc_path = out / "associations.txt"
        pairs = write_associations(rgb_msgs, depth_msgs, assoc_path)
        print(f"RGB frames:   {len(rgb_msgs)}")
        print(f"Depth frames: {len(depth_msgs)}")
        print(f"Associations: {pairs} -> {assoc_path}")
        return 0 if pairs else 1

    if args.bag is None:
        parser.error("bag path is required unless --associations-only is set")

    store = get_typestore(Stores.ROS1_NOETIC)
    rgb_msgs: dict[str, Path] = {}
    depth_msgs: dict[str, Path] = {}

    with Reader(args.bag) as reader:
        topics = {c.topic for c in reader.connections}
        if RGB_TOPIC not in topics or DEPTH_TOPIC not in topics:
            print("Topics found:", sorted(topics), file=sys.stderr)
            raise SystemExit(f"Expected {RGB_TOPIC} and {DEPTH_TOPIC}")

        want = {RGB_TOPIC, DEPTH_TOPIC}
        conns = [c for c in reader.connections if c.topic in want]
        count = 0
        for _conn, _ts, raw in reader.messages(connections=conns):
            msg = store.deserialize_ros1(raw, _conn.msgtype)
            t = stamp_to_str(msg.header.stamp)
            if _conn.topic == RGB_TOPIC:
                path = rgb_dir / f"{t}.png"
                if not path.exists():
                    cv2.imwrite(str(path), image_to_cv2(msg))
                rgb_msgs[t] = path
            else:
                path = depth_dir / f"{t}.png"
                if not path.exists():
                    cv2.imwrite(str(path), depth_to_tum_png(image_to_cv2(msg)))
                depth_msgs[t] = path
            count += 1
            if args.max_frames and count >= args.max_frames * 2:
                break

    assoc_path = out / "associations.txt"
    pairs = write_associations(rgb_msgs, depth_msgs, assoc_path)

    print(f"RGB frames:   {len(rgb_msgs)}")
    print(f"Depth frames: {len(depth_msgs)}")
    print(f"Associations: {pairs} -> {assoc_path}")
    return 0 if pairs else 1


if __name__ == "__main__":
    raise SystemExit(main())
