#!/usr/bin/env python3
"""Export one clip from the Remotion motion library (clips.json, generated
from CMU mocap data) into a small Godot-readable JSON in ../data/.

Usage: python3 tools/export_walk_clip.py [clip_name]   (default: walk)
Idle/run/etc. can follow the same route: pass the clip name, then load
data/<name>_clip.json with scripts/mocap_clip.gd.

Pose format (same as src/motion/motion.ts): per frame, per joint
[x, y, z] where x is screen-right (direction of travel), y is up with
ground = 0, z is toward the viewer, positions relative to the root x.
Units are px at scale 1, where the figure is about 420 px tall.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.expanduser(
    "~/workspace/remotion/stickman-duel/src/motion/clips.json")
OUT_DIR = os.path.join(HERE, "..", "data")


def main() -> None:
    name = sys.argv[1] if len(sys.argv) > 1 else "walk"
    with open(SRC) as fh:
        lib = json.load(fh)
    if name not in lib["clips"]:
        sys.exit(f"unknown clip {name}; have {', '.join(lib['clips'])}")
    clip = lib["clips"][name]
    joints = lib["joints"]
    nj = len(joints)
    data = clip["data"]
    assert len(data) == clip["frames"] * nj * 3, "unexpected data length"
    poses = []
    for f in range(clip["frames"]):
        frame = []
        for j in range(nj):
            i = (f * nj + j) * 3
            frame.append([round(data[i + k], 2) for k in range(3)])
        poses.append(frame)
    out = {
        "name": clip["name"],
        "label": clip["label"],
        "source": clip["source"],
        "credit": lib["credit"],
        "fps": clip["fps"],
        "frames": clip["frames"],
        "loop": clip["loop"],
        "speed": clip["speed"],  # px per frame at scale 1
        "contacts": clip["contacts"],
        "support": clip["support"],
        "joints": joints,
        "bones": lib["bones"],
        "head_r": lib["headR"],
        "poses": poses,
    }
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, f"{name}_clip.json")
    with open(path, "w") as fh:
        json.dump(out, fh, separators=(",", ":"))
        fh.write("\n")
    print(f"wrote {path}: {clip['frames']} frames, {nj} joints, "
          f"speed {clip['speed']} px/frame @ {clip['fps']} fps, "
          f"source {clip['source']}")


if __name__ == "__main__":
    main()
