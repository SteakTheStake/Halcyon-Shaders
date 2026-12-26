# Working on Halcyon Native

Read this file and [the design guide](docs/DESIGN.md) before changing the renderer. Read [the build record](docs/STATUS.md) to find the next unresolved test. Check [the active roadmap](docs/ROADMAP.md) for the next scene, dependencies and acceptance criteria. Keep the roadmap in sync with verified builds. Keep these files current so another session can tell what actually runs.

## Purpose

Build an independent Iris renderer with the visual language of the user's Halcyon screenshots. It should feel inviting in ordinary play and hold up to a still photograph. In a conflict, protect readable gameplay, stable motion, coherent lighting and frame time in that order. A spectacular still with a flickering horizon fails.

## Independence

- Treat this directory as the complete implementation. Work here even when the shell opens in a shader pack elsewhere. Do not open another pack to see how it solved a rendering problem. No imports, patches, hidden dependencies, repackaging, translation of existing implementations, or borrowed textures, settings or menus.
- Use the user's visual references to describe a visible outcome. Design the math and interfaces here. Use published Iris APIs and standard GLSL. Record any new external material, its author, origin, exact terms and use before it enters the tree. Keep all development tools out of the runtime archive.
- Keep the AI-assisted origin explicit. A new directory and passing tests cannot establish the provenance of a future contribution. Check source and assets individually before any public release. Preserve the old project untouched.
- Never put instance configs, screenshots with private details, saves, credentials or other projects in a build. No publishing, selecting a different shader for the user or modifying a world as part of a routine build.

## How to work

1. Name the scene and the failure in visible terms. Save a baseline with the camera, time, weather, selected profile, grid and film stock held fixed. If a game capture is unavailable, label the substitution and keep the real scene pending.
2. Locate the earliest wrong signal. Inspect raw albedo, light level, visibility, linear color, depth, reflection confidence and transmittance before changing the display curve. Avoid adjusting a global treatment to hide a local error.
3. Make one bounded change. Edit `shaders/lib` and `shaders/program`. Use `build.py` for program routing. Files in `out/preview` are generated. Check all callers, especially water reflecting a sky that also appears in the main view.
4. Keep defaults intentional. Preserve High as the initial working preset, the 16×16 water grid and rounded cube sky. Change quality by varying work. Keep art controls independent of the five tiers. Every exposed option needs a label, a meaningful range and a safe default.
5. Run `python -B tools/check.py` and `python -B build.py`. Run `python -B tools/lighting_checks.py`, `python -B tools/optics_checks.py`, `python -B tools/ice_checks.py`, `python -B tools/reflection_checks.py`, `python -B tools/transport_checks.py` and `python -B tools/sky_checks.py`. For lighting changes also run `tools/shadow_checks.py`, `tools/lamp_checks.py` and `tools/contact_checks.py`, then render the studies after visual changes. For client integration follow [the isolated playtest](docs/PLAYTEST.md) with a fresh run number. Validate the generated GLSL across all dimensions, quality tiers and branch extremes. Use `--motion` for paired moving trials and `--indirect 0` for a separate lighting control. Record failures and missing evidence.
   Also run `python -B -m unittest discover -s tools -p "*_checks.py"` for the additional water, camera, sky, material, horizon and history fixtures. Run the cascade benchmark separately using [CASCADES.md](docs/CASCADES.md). Keep driver link batches and client timings sequential.
6. A build for this workstation may go alongside the old pack in the MintRay-Lab instance as `Halcyon-Native.zip`. Use the explicit installer in the guide. Leave the active pack, saved settings, Testing instance shaderpacks, and unrelated files alone. Roll back only a Native build.
7. Update `docs/STATUS.md` with evidence, limits and the next concrete experiment. Use precise verbs such as built, linked, rendered offscreen and observed in game. Claim only the highest stage actually completed.

## Stop conditions

Do not promote a build with unknown source rights, broken program links, missing geometry, unbounded loops, persistent temporal trails, flash hazards, unexplained frame time spikes or corrupt settings. Keep it as a local experiment. A reversible change and a clear failure report beat a cosmetic workaround.
