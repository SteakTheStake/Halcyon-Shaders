# Cave light study

**Keep HRC in the lab.** At similar measured cost in this slice, 32 direct rays gave lower direct error and used far less memory. Holographic radiance cascades (HRC) gave slightly lower reflected error. Both kept the sealed chamber dark. Ordinary cascades were fast but leaked light through the partition. These results do not justify a 3D port.

## Reproduce

From the native root with NumPy and ModernGL available, run the following command.

```powershell
python -B tools/cascade_checks.py --samples 21 --layers
```

Open [the local comparison](../out/cascades/index.html) to switch between direct light and one diffuse bounce. Hover over any of the four panels to read linear values. The signed error view uses the same scale across methods. A positive difference appears amber and a negative one blue.

[Metrics](../out/cascades/metrics.json) retain all configurations. The file `out/cascades/transport.npz` contains the scene, four wall-face values per cell, and the full output of each method. With `--layers`, the archive also contains the direct pass buffers before reduction. For HRC, `edgesS` stores radiance and transmission for span S in quadrant, column, transverse coordinate, direction order. The downward passes start at pass 7 with span 32 and end at pass 12 with span 1. Ordinary cascade passes 0–3 hold the merged radial intervals from far to near. Everything runs offscreen. No production shader or capture depends on these tools.

## Recorded run

The test used a 64 × 64 synthetic cave and an NVIDIA GeForce RTX 3070, OpenGL 4.3.0 NVIDIA 617.42. Each direct solve had three warmups and 21 timer queries. Numbers include dispatches and barriers. Small jobs can stall on host submission. The broad p95 spread merits repeat testing. Times exclude compilation, texture upload, readback, diagnostic snapshots and the secondary solve. No game frame rate follows from these measurements.

| Configuration | Median ms | p95 ms | KiB | Direct RMSE | Bounce RMSE | Sealed peak | Corner bounce |
|---|---:|---:|---:|---:|---:|---:|---:|
| Direct 1,024 | 6.6970 | 7.2561 | 16 | 0 | 0 | 0 | 0.008265 |
| Direct 512 | 3.4703 | 3.8144 | 16 | 0.000527 | 0.000099 | 0 | 0.008253 |
| Direct 32 | 0.2089 | 0.4700 | 16 | 0.007840 | 0.001462 | 0 | 0.008014 |
| Flood 4 | 0.0195 | 0.6001 | 32 | 0.045739 | 0.023472 | 0 | 0 |
| Flood 16 | 0.1157 | 0.3072 | 32 | 0.040601 | 0.021059 | 0 | 0.000322 |
| Flood 32 | 0.2499 | 0.6902 | 32 | 0.040090 | 0.021030 | 0 | 0.000380 |
| Radial 8 | 0.0440 | 0.2714 | 272 | 0.011996 | 0.002480 | 0.015625 | 0.007149 |
| Radial 16 | 0.0512 | 0.3133 | 528 | 0.007060 | 0.002648 | 0.023242 | 0.007484 |
| Radial 64 | 0.0973 | 0.1976 | 2,064 | 0.008088 | 0.002585 | 0.020312 | 0.007403 |
| HRC 4 raw | 0.2560 | 0.4895 | 1,294 | 0.012005 | 0.002091 | 0 | 0.008076 |
| HRC 4 | 0.2386 | 0.4301 | 1,294 | 0.008756 | 0.001475 | 0 | 0.008130 |
| HRC 8 | 0.1997 | 0.3215 | 1,294 | 0.008933 | 0.001430 | 0 | 0.008304 |

The memory column counts allocated solver buffers including output. The shared 16 KiB cell map and 64 KiB reflected source texture are additional. Driver and host allocations are excluded.

## Scene and metrics

The bottom chamber has a unit emitter, a partial occluder and a full one-cell partition at x = 29. The upper corridor turns through 90 degrees beyond a second emitter of strength 0.72. Each open receiver measures mean incident radiance over the full circle. RMSE includes all open cells. The reference uses 1,024 evenly spaced directions with exact cell traversal. A 512-ray repeat estimates sampling error. An isolated emitter test checks the angular size of a unit square and zero visibility through a wall.

The sealed peak is the maximum **direct** response across the entire enclosed room. Restricting measurement to the three columns nearest the central part of the partition would hide a serious failure. Radial 16 peaked at 0.000977 in the narrow strip and 0.023242 in the full room. The corner is a 3 × 3 patch starting at (33,55). Direct reference there is zero. Flood 32 transferred 0.000275 around the bend in the direct solve.

For the reflected test, each wall face independently integrates cosine-weighted incoming light from the direct reference, with diffuse reflectance 0.42. The next solve turns the original emitters black and uses exactly those wall sources for every method. This isolates the second transport step. A production solver would also have to generate the wall lighting. Every method is tested with lamps extinguished and at half intensity.

## Algorithms and limits

The radial solver samples four distance intervals ending at 1.5, 6, 24 and 96 cells. Probe spacing doubles as direction count quadruples. Interpolation near occlusion boundaries can mix light from disconnected spaces. The flood comparison propagates to four neighbours, blending peak and mean energy with attenuation. It can diffuse around corners before any explicit bounce.

The independent HRC experiment follows the geometric ideas in sections 3–4 of Freeman, Sannikov and Margel, [Holographic Radiance Cascades for 2D Global Illumination](https://arxiv.org/abs/2505.02041). Four orthogonal probe fields retain transverse density. A hierarchy of short ray intervals supplies the boundaries of angular sectors. The number in each HRC row is the largest directly traced span. Larger spans combine adjacent intervals. A final cross filter averages only open neighbours. The raw row bypasses this filter. The implementation is original AI-assisted Python and GLSL. No source files or assets from the paper or another renderer were included.

This study uses scalar radiance, opaque cells, static geometry, single-precision buffers and one grid alignment. Before any 3D work, repeat with offset partitions, moving emitters, several map sizes and matched memory budgets. A promising variant still needs vertical shafts, a second floor and colored transmission tests. Keep these probes separate from temporal screen-space transport until the same energy can be accounted for exactly once.
