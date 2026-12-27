# Halcyon Foundry

Start in the [quarry](../out/Foundry.html) with the fallen log. The grain should keep running along the trunk, turn into rings on the cut end and break at a short split. In Wildflowers, look at the turf along the front of the sun patch. Individual leaves should catch light in different directions. The dark soil and flowers should keep their original colors.

## Player controls

In **Materials**, leave **Procedural Terrain Relief** on and set **Terrain Microstructure** to Natural. Switch **Foundry Materials** between Baked and Procedural to compare the new fields with the Preview 23 treatment. Fine adds a second, smaller layer of grains. Terrain Microstructure Off disables both detail paths. The art choice is independent of the five performance profiles.

The game loads one 4 MiB raw texture. No generator, external resource pack or separate runtime is required. Selecting Procedural skips the shader lookups. Iris can still allocate the declared texture. The previous ZIP has no such allocation.

## Source and layout

This is original AI-assisted work in the Native project. The bake uses only mathematical fields and fixed seeds. No photo, block sprite, external texture or other shader pack was an input. The game supplies the underlying pigment. Standard pack builds use the checked-in [atlas](../shaders/textures/foundry.bin) and leave the Blood source out of the ZIP.

[Fields](../tools/foundry/fields.blood) wraps each lattice before evaluating its sites. [Materials](../tools/foundry/materials.blood) combines fields in tile coordinates. [The encoder](../tools/foundry/main.blood) wraps neighboring height samples within their own quadrant. Each row contains 1,024 RGBA8 texels, without a header, padding or mip chain. Coordinates below are the coordinates supplied to the sampler.

| Tile | Detail | Mask |
| --- | --- | --- |
| 0, 0 · Stone | Warped flakes, intermittent joints, small mineral grains | Bed color and mica |
| 1, 0 · Timber | Bent long fibres, inclusions and interrupted splits | Heartwood and split shading |
| 0, 1 · Turf | Four stands of tapered leaves with varying lean and curvature | Dry blades against fresh growth |
| 1, 1 · Sediment | Silt, fine grains and scattered darker chips | Silt and inclusion density |

Red and green store centered finite differences in the two tile axes. The generator uses a lower scale for the steeper grass profile. Blue carries relative pigment and alpha carries the mask. Alpha never changes block coverage. The [terrain shader](../shaders/lib/surface.glsl) wraps all four bilinear taps in the same 512 × 512 tile. It orients the slopes in the surface frame and uses independent slow modulation to break repetition. Log state selects the fibre axis. Cut rings and short checks are evaluated in the shader to align with the block ends.

The main atlas contribution falls from full at 0.005 to zero at 0.016 blocks per pixel. Fine adds a rotated sediment sample, fading between 0.003 and 0.009. Broad relief fades separately. A sampler with dimensions other than 1,024 × 1,024 selects the procedural path. An invalid resource can still prevent Iris from loading a pack. The builder rejects a missing or incorrectly sized file before installation.

The existing [scene guard](../shaders/program/scene.frag.glsl) restricts reconstruction to eligible opaque 16-pixel faces with no authored LabPBR material. Custom 16-pixel sprites can still qualify. A height field affects shading and color only. It leaves the mesh, silhouette and collision surface intact.

## Regenerate

Use [Blood](https://github.com/anomalyco/blood) v0.0.25 with its native compiler configured. From the repository root, run the read-only comparison first.

```powershell
python -B tools/bake_foundry.py
```

The tool runs the Blood tests, checker, linter and release build in order. It generates two files in a temporary directory, verifies their size and identity, then compares the result with the checked-in atlas. The Preview 24 atlas SHA-256 is `e85c0741c62897db1f0edc80a104f18f4799ddc4ddb2257cb8a3a91c84d9e01b`. Reproducibility was checked with the local Windows toolchain.

After an intentional field edit, run the following commands. Review per-tile means and slope ranges before changing the centering values in GLSL. Repeat the [matched game scenes](PLAYTEST.md#land-and-light) and inspect a real walk before claiming stability in motion.

```powershell
python -B tools/bake_foundry.py --write
python -B tools/check.py
python -B build.py
python -B tools/surface_checks.py
python -B tools/surface_bench.py
```
