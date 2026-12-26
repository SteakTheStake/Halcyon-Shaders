"""Encode the four game shots at their measured cadence. Requires FFmpeg."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import statistics
import subprocess

OUT = Path(__file__).resolve().parents[1] / "out"


def encode(run):
    root = OUT / f"play-{run}"
    record = json.loads((root / "results.json").read_text("utf8"))
    pack = root / "shaderpacks/Halcyon-Native.zip"
    if record.get("ocean_reel") != 240 or hashlib.sha256(pack.read_bytes()).hexdigest() != record["pack_sha256"]:
        raise ValueError("Expected a completed ocean reel with its original archive")
    text = (root / "run.log").read_text(encoding="utf8", errors="replace")
    times = [(int(i), int(t)) for i, t in re.findall(r"NATIVE_REEL surf(\d+) (\d+)", text)]
    if [i for i, _ in times] != list(range(240)):
        raise ValueError("Missing or out of order frame timestamps")
    lines = ["ffconcat version 1.0"]
    for start in range(0, 240, 60):
        # Drop teleport and weather preparation time between shots.
        gaps = [(times[i+1][1] - times[i][1]) / 1e9 for i in range(start, start+59)]
        if min(gaps) <= 0:
            raise ValueError("Non-monotonic capture timestamps")
        gaps.append(statistics.median(gaps))
        print(f"Shot {1+start//60}   {sum(gaps):.2f} seconds   {statistics.median(gaps)*1000:.2f} ms median interval")
        for i, dt in enumerate(gaps, start):
            lines.extend([f"file reel/surf{i:04d}.png", "option framerate 1000", f"duration {dt:.6f}"])
    script = root / "ocean.ffconcat"
    script.write_text("\n".join(lines)+"\n", encoding="ascii")
    movie = root / "Ocean.mp4"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-n", "-f", "concat", "-safe", "0",
                    "-i", str(script), "-an", "-fps_mode", "vfr", "-c:v", "libx264",
                    "-crf", "15", "-preset", "fast", "-pix_fmt", "yuv420p",
                    "-movflags", "+faststart", str(movie)], check=True)
    stats = json.loads(subprocess.check_output(["ffprobe", "-v", "error", "-select_streams", "v",
                       "-show_entries", "stream=width,height,nb_frames,duration", "-of", "json",
                       str(movie)]))["streams"][0]
    if (stats["width"], stats["height"], int(stats["nb_frames"])) != (1600, 900, 240):
        raise ValueError(f"Unexpected output {stats}")
    print(movie, stats)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=int)
    encode(parser.parse_args().run)
