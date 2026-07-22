"""
Kinetic Fusion Prototype (Python)
Phase 1: offline fusion of Watch IMU + Vision body tracking data.

Usage:
    python fusion.py --watch watch_recording.jsonl --vision vision_recording.jsonl
"""

import json
import argparse
from dataclasses import dataclass
from typing import Optional


# ── Data Models (mirroring Swift KineticTypes) ──────────────────────

@dataclass
class Vector3:
    x: float
    y: float
    z: float


@dataclass
class Quaternion:
    x: float
    y: float
    z: float
    w: float


@dataclass
class WristMotionData:
    timestamp: float
    acceleration: Vector3
    rotation_rate: Vector3
    attitude: Optional[Quaternion]
    gravity: Optional[Vector3]


@dataclass
class JointPosition:
    name: str
    position: Vector3
    is_tracked: bool
    confidence: float


@dataclass
class BodyPoseFrame:
    timestamp: float
    joints: list[JointPosition]


@dataclass
class FusedSkeleton:
    timestamp: float
    joints: list[JointPosition]
    wrist_trajectory: Optional[list[Vector3]]


# ── JSON Lines Reader ──────────────────────────────────────────────

def read_recording(path: str) -> tuple[dict, list[dict]]:
    session = None
    frames = []
    with open(path) as f:
        for i, line in enumerate(f):
            data = json.loads(line)
            if i == 0:
                session = data
            else:
                frames.append(data)
    return session, frames


# ── Fusion Logic (placeholder) ─────────────────────────────────────

def fuse(watch_data: list[WristMotionData],
         vision_data: list[BodyPoseFrame]) -> list[FusedSkeleton]:
    """
    Align Watch and Vision data streams, then fuse into continuous skeletons.
    Phase 1: simple time-aligned passthrough + wrist trajectory.
    """

    vision_index = 0
    fused: list[FusedSkeleton] = []

    # For each Watch frame, find the nearest Vision frame in time
    for w in watch_data:
        # Find closest Vision frame
        while (vision_index + 1 < len(vision_data) and
               vision_data[vision_index + 1].timestamp < w.timestamp):
            vision_index += 1

        v = vision_data[vision_index] if vision_index < len(vision_data) else None

        # Build wrist trajectory (last N wrist positions)
        wrist_positions = []
        if v:
            wrist = next((j for j in v.joints if j.name in ("leftWrist", "rightWrist")), None)
            if wrist:
                wrist_positions = [wrist.position]

        fused.append(FusedSkeleton(
            timestamp=w.timestamp,
            joints=v.joints if v else [],
            wrist_trajectory=wrist_positions or None,
        ))

    return fused


# ── Main ───────────────────────────────────────────────────────────

def parse_recording(path: str):
    session, frames = read_recording(path)
    print(f"  Session: {session.get('id', 'unknown')}")
    print(f"  Device:  {session.get('deviceType', 'unknown')}")
    print(f"  Frames:  {len(frames)}")

    parsed = []
    for f in frames:
        kind = next(iter(f.keys()))
        if kind == "wrist":
            d = f["wrist"]
            parsed.append(WristMotionData(
                timestamp=d["timestamp"],
                acceleration=Vector3(**d["acceleration"]),
                rotation_rate=Vector3(**d["rotationRate"]),
                attitude=Quaternion(**d["attitude"]) if d.get("attitude") else None,
                gravity=Vector3(**d["gravity"]) if d.get("gravity") else None,
            ))
        elif kind == "body":
            d = f["body"]
            joints = [JointPosition(
                name=j["name"],
                position=Vector3(**j["position"]),
                is_tracked=j["isTracked"],
                confidence=j["confidence"],
            ) for j in d.get("joints", [])]
            parsed.append(BodyPoseFrame(timestamp=d["timestamp"], joints=joints))
    return parsed


def main():
    parser = argparse.ArgumentParser(description="Kinetic Fusion Prototype")
    parser.add_argument("--watch", required=True, help="Watch recording .jsonl")
    parser.add_argument("--vision", required=True, help="Vision recording .jsonl")
    parser.add_argument("--output", default="fused_output.jsonl", help="Output path")
    args = parser.parse_args()

    print("Loading Watch data...")
    watch_data = parse_recording(args.watch)
    print(f"  Parsed {len(watch_data)} frames")

    print("Loading Vision data...")
    vision_data = parse_recording(args.vision)
    print(f"  Parsed {len(vision_data)} frames")

    print("Fusing...")
    fused = fuse(watch_data, vision_data)

    with open(args.output, "w") as f:
        for skel in fused:
            f.write(json.dumps({
                "timestamp": skel.timestamp,
                "jointCount": len(skel.joints),
                "hasWrist": skel.wrist_trajectory is not None,
            }) + "\n")

    print(f"Done. Fused {len(fused)} skeletons -> {args.output}")


if __name__ == "__main__":
    main()
