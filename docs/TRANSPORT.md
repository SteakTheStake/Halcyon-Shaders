# Native transport experiments, Preview 15

These opt-in Overworld passes use the frozen opaque frame. They do not change the quality presets. Treat the synthetic results below as engineering checks. For an in-game comparison, see the [fixed-camera cave study](STATUS.md).

## Diffuse paths

| HN_TRACE_GI | Work |
| --- | --- |
| 0 | Existing spiral exchange |
| 1 | Existing short local ray marcher |
| 2 | One new path per half-resolution pixel, up to two diffuse bounces |
| 3 | Same with up to four bounces and a longer trace |
| 4 | Four-bounce experiment with temporal and spatial reservoir replay |

Modes 2–4 first reduce 4×4 opaque depth tiles to positive linear min/max intervals in colortex11. The trace tests coarse intervals before individual depth samples and refines crossings five times. It can miss thin occluders between steps. Off-screen samples add zero, leaving ambient light to the other passes.

The half-resolution history stores indirect RGB and packed age, rejection and confidence in colortex12. Colortex13 stores positive linear view depth, a frame stamp and cardinal face, a quantized material color key and a luminance statistic. Reprojection checks the previous camera, frustum, frame stamp, depth, plane, face and key. Movement of the camera is supported. There are no object motion vectors. Substituting the same color and face at the same depth can defeat rejection. Translucency, nonterrain, foliage and underwater views do not accumulate.

Modes 2 and 3 accumulate the first and second luminance moments with a 16-frame effective history cap. Changing a source without changing receiver geometry can leave a decaying return. Mode 4 stores a replayable canonical sample, normalized weight and count in colortex14. It retraces reused samples against current visibility, uses squared frame differences to estimate variance and never accumulates stale RGB. It can look noisier. Modes 2 and 3 use a compact 3x3 variance-aware gather at full resolution.

In mode 4, a fresh candidate and up to two valid replays are already evaluated against the current frame. Keep a randomly selected, normalized winner for the next frame. For display, sum each retraced return times its input weight and represented count, then divide by the total count. This averages over the selection roll without extra rays. It still depends on a small number of correlated samples. It does not establish unbiased general-purpose ReSTIR GI.

Mode 4 defers the first receiver's reflectance until the full-resolution resolve. Its colortex12 contains incoming diffuse light, and its colortex13 variance is in the same units. This avoids dividing by dark pigments. All later bounces include the actual donor reflectance. Three half-resolution 3×3 passes run at spacings 1, 2 and 4. Each pass rejects different faces and planes. Wider passes use variance to preserve lighting boundaries. Only colortex1 flips during filtering. A 2x2 geometry-aware upsample restores receiver color at full resolution. The raw history and replay samples remain independent of the filter.

At 2560x1440, colortex11 is 640x360 RG32F. Targets 12 and 13 are 1280x720 RGBA16F. Mode 4 adds 1 and 14 at the same half resolution and format. Counting two sides per target gives about 31.6 MiB for modes 2 and 3 or 59.8 MiB for mode 4. Verify actual allocation and GPU time in Iris.

| Diagnostic | Interpretation |
| --- | --- |
| 3 | Visible depth |
| 10 | Filtered indirect |
| 13 | History age divided by 16 |
| 14 | Green reuse, magenta camera reset, yellow outside frame, blue stale, cyan face mismatch, orange surface mismatch, red plane or depth mismatch |
| 15 | Current first-hit confidence |
| 16 | Six times estimated pre-filter luminance standard deviation, clamped |

Views 17 and 18 show camera motion and temporal blend weight. See [Photography](DESIGN.md#photography).

## Local reflections

The optional reflection fallback traces the existing occupancy field up to 15 blocks. A lamp returns warm or cool emission. Blockers suppress the environment, optionally using nearby flood light on their visible side. Water and cutouts attenuate the ray. High ray budgets allow four additional roughness taps. The screen-space hit still takes priority. The field contains no texture color or complete geometry, so this cannot reproduce arbitrary off-screen objects. Check moving lamps, leaves, waterlogged blocks and steep views in game.

## Offscreen results

Run these from the Native directory with the existing QA dependencies.

```powershell
python -B tools/transport_checks.py
python -B tools/transport_history_checks.py
python -B tools/transport_reflection_checks.py
python -B tools/reflection_checks.py
python -B tools/contact_checks.py
python -B tools/temporal_checks.py
```

On the RTX 3070, the history tests used a 96×96 perspective wall beside a warm perpendicular donor. The [measured values](../out/filter17.log) use raw incoming light scaled by the synthetic receiver’s reflectance (0.86²) before filtering. It gives mean red and the temporal standard deviation of the region mean across 208 measured frames after 16 warmup frames. These compare the same number of frames at different tracing costs.

| Mode 4 proposal reuse | Mean | Temporal SD |
| --- | ---: | ---: |
| None | 0.069605 | 0.006532 |
| Temporal | 0.069655 | 0.003439 |
| Spatial | 0.069140 | 0.004762 |
| Both | 0.069417 | 0.003542 |

All four replay variants returned zero immediately after removing the donor radiance. The filter retained alternating black, white and saturated stripes under a constant input and transferred no light across a depth step or face change. Separate fixtures checked coarse depth, camera translations, FOV jumps, material and depth changes, entering water, odd-sized images, a flat white wall, a newly revealed surface and local lamp occlusion. The local tests exercise the shared GLSL function against synthetic voxel data. They do not establish in-game coverage. Next compare a moving fence and an emissive corridor at equal GPU cost with fixed exposure, shadows and camera path.
