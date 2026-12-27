"""Common production texture and shader switches for offscreen terrain probes."""
from pathlib import Path
import re


FOUNDRY = Path(__file__).resolve().parents[1] / "shaders/textures/foundry.bin"


def foundry_texture(ctx):
    raw = FOUNDRY.read_bytes()
    if len(raw) != 1024 * 1024 * 4:
        raise ValueError(f"{FOUNDRY} must be a raw 1024 x 1024 RGBA8 atlas")
    return ctx.texture((1024, 1024), 4, raw, dtype="f1")


def surface_variant(src, detail, foundry):
    for key, value in (("HN_SURFACE_DETAIL", detail), ("HN_FOUNDRY", foundry)):
        src, count = re.subn(r"^#define "+key+r" \d+", f"#define {key} {value}", src, flags=re.M)
        if count != 1:
            raise ValueError(f"Expected a single {key} definition, found {count}")
    return src
