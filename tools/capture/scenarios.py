"""List the Wellface 2 capture set for a device as theme, frame and BB."""

import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DESIGN_OUT = ROOT / "design" / "wellface-2" / "out"
DEVICE_SIZES = {"fr265": 416, "fr265s": 360}
SNAP_LEVELS = (4, 7, 8, 11, 43, 46, 47, 50)


def read_spec() -> dict:
    return json.loads((DESIGN_OUT / "spec.json").read_text())


def catalog_frames(spec: dict, device: str) -> list[tuple[str, str]]:
    size = str(DEVICE_SIZES[device])
    paths = (Path(path) for path in spec["draw_calls"])
    return [(path.parent.name, path.stem) for path in paths if path.parts[0] == size]


def capture_set(spec: dict, device: str) -> list[tuple[str, str, int | None]]:
    frames = [(theme, frame, None) for theme, frame in catalog_frames(spec, device)]
    if DEVICE_SIZES[device] == 360:
        frames.extend(("mint", f"snap-bb-{bb}", bb) for bb in SNAP_LEVELS)
    return frames


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("device", choices=DEVICE_SIZES)
    parser.add_argument("frame", nargs="?", default="all")
    args = parser.parse_args()
    frames = capture_set(read_spec(), args.device)
    if args.frame != "all":
        frames = [entry for entry in frames if entry[1] == args.frame and entry[2] is not None]
        if not frames:
            parser.error(f"unknown snap frame for {args.device}: {args.frame}")
    for theme, frame, bb in frames:
        print(theme, frame, "null" if bb is None else bb)


if __name__ == "__main__":
    main()
