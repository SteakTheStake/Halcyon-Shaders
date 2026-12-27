"""Rebuild the original terrain atlas with Blood, or check it without modifying the tree."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "tools/foundry"
TARGET = ROOT / "shaders/textures/foundry.bin"


def generate(blood, work):
    def run(*args):
        subprocess.run(args, cwd=PROJECT, check=True)

    for check in ("test", "check", "lint"):
        run(blood, check)
    binary = work / ("foundry.exe" if os.name == "nt" else "foundry")
    run(blood, "build", "--release", "-o", binary)
    a, b = work / "a.bin", work / "b.bin"
    run(binary, a)
    run(binary, b)
    data = a.read_bytes()
    if len(data) != 1024 * 1024 * 4 or data != b.read_bytes():
        raise ValueError("Invalid size or inconsistent Foundry output")
    return data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="replace the checked-in atlas after validation")
    args = parser.parse_args()
    blood = shutil.which("blood")
    if not blood:
        parser.error("Blood v0.0.25 is required to regenerate the atlas. Regular pack builds use build.py.")
    with tempfile.TemporaryDirectory(prefix="halcyon-foundry-") as temp:
        data = generate(blood, Path(temp).resolve())
    print("Atlas SHA-256", hashlib.sha256(data).hexdigest())
    if TARGET.is_file() and TARGET.read_bytes() == data:
        print("Matches the packaged atlas byte for byte.")
        return
    if not args.write:
        raise SystemExit("Atlas differs. Inspect the generator and use --write to accept the result.")
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=TARGET.parent, delete=False) as out:
        stage = Path(out.name)
        out.write(data)
    try:
        stage.replace(TARGET)
    finally:
        stage.unlink(missing_ok=True)
    print("Wrote", TARGET)


if __name__ == "__main__":
    main()
