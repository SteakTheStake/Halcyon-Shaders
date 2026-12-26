# Earlier plans and research • Previews 04–10

Historical notes for reproducing experiments. Use [the active roadmap](ROADMAP.md) for priorities and [the build record](STATUS.md) for implementation status.

# Halcyon Native • The river, the lamp and the sky

**Proposal following [Preview 04](STATUS.md)** · [Open the interactive river study](flow.html) · [Renderer guide](DESIGN.md) · [Isolated playtest](PLAYTEST.md)

The next shot I want to earn is a lantern on a wooden pier at dusk. You can watch a ribbon of foam split around the pilings and rejoin downstream. A sheltered pocket stays glassy enough to see the sand below. As the camera turns away from the lantern, the post still casts a warm-edged shadow on the bank. One short walk tests water, occlusion, reflections and motion.

Build this in two increments. First get reliable near-field geometry and currents. Then give lamps the same understanding of obstacles. Keep the existing wave and lighting paths available throughout. The only working addition described here is the browser study. The numbered milestones are proposed experiments.

## 01 — Establish a trustworthy starting point

The [recorded High runs](STATUS.md) on the RTX 3070 at 2560 × 1440 showed the rainy route moving from 5.041 to 7.381 ms at p95 between Previews 03 and 04. The shallow pool reached 10.173 ms at p95 in 04. With indirect sampling off, the route reached 5.856 ms. Each condition ran once with other GPU activity. These are draw times. The cause is unresolved.

1. Reuse `tools/NativeScene.java` and `tools/playtest.py --motion`. Alternate 03, 04 and 04 with `--indirect 0`, three idle runs apiece. Keep the 8-chunk route for comparability and repeat the pool and coast at 16 chunks for the High decision. Sync clocks, utilization and memory with pass timestamps. Separate capture runs from timing runs.
2. Compare p50, p95, p99, slowest tick and run-to-run spread. Isolate indirect, water reflection, refraction and edge smoothing one at a time. Resolve the pool spike or bound its variability before adding work. Check leaf silhouettes in motion, the hand, break particles, glass over ice, moving entities and reloads.
3. Add the pier scene with a removable piling, a tidal inlet, a sealed pond, a one-block gap, a waterfall, a bridge and a second pool below it. Record overhead, grazing and underwater angles. Walk far enough to cross the edge of the proposed map, reverse and teleport back.

**Proposed limits.** Retain the [High median target](DESIGN.md) of 12.5 ms at 16 chunks. Start with incremental median allowances of 0.35 ms for collecting geometry, 0.35 ms for currents and 0.50 ms for lamp visibility, counting each cost once. Keep added resources under 16 MiB. Revisit if paired p95 rises more than 1.5 ms across the combined work, or any new recurring hitch appears. If the measured variation exceeds the effect, repeat the tests. These are design limits, with no claim of available headroom.

## 02 — Prove what the shader can see

Start with a debug view of the pier. The first deliverable is a map that distinguishes a solid post, a wet surface, a lantern and an unknown cell as the camera turns. A missing face must never silently become a clear light path.

- **Probe the active client.** The current GLSL 330 build uses an Overworld shadow pass with `shadowTranslucent=false`. Check [Iris feature flags](https://shaders.properties/current/reference/shadersproperties/flags/) for `CUSTOM_IMAGES`, `COMPUTE_SHADERS` and `REVERSED_CULLING`. Use an isolated higher-GLSL test variant first. Verify linking, resource allocation and the unmodified fallback on the actual 1.21.11 client.
- **Collect a bounded sample.** Try a camera-centered, block-aligned 64 × 32 × 64 [3D image](https://shaders.properties/current/reference/buffers/custom_images/). One R32UI word per cell costs 0.5 MiB. Record material flags, coverage and emission class with deterministic atomic writes. Use integer block coordinates plus a local fraction. Clear first, then verify writes are visible in [shadowcomp](https://shaders.properties/current/reference/programs/shadow_comp/). Rebuild before attempting history.
- **Prove coverage.** Test [local reversed culling](https://shaders.properties/current/reference/shadersproperties/rendering/) and [translucent shadow geometry](https://shaders.properties/current/reference/shadersproperties/ordering/). Capture water before discarding it from solar depth. Compare the shadow map with the control. Detect holes from missing geometry, hidden faces and duplicate submissions. Check the cost of extra draws independently. Inspect waterlogged stairs, glass, leaves, torches, bubble columns and chunks loading. Treat ambiguous cells as low confidence. Fade to existing shading at the bounds.
- **Decision.** Compare each material slice to the fixture's known block coordinates at four camera headings. Require consistent classification of all test posts and dam faces, no residual cells after removal, no new water shadows and no stale state after reload. If those checks fail, retain the visual baseline and record the coverage gap. Do not make an extra mod a prerequisite.

## 03 — Make current visible before adding more waves

[Try the river study](flow.html). Switch between **Open reach** and **Narrow gap**, reverse the drive, then select **Dam**. An independent steady 2D model relaxes a scalar water level over connected wet cells. Shared faces carry the difference between levels. Solid faces carry zero flow. The diagram uses an imposed level difference across the map. Its arrows visualize direction and relative speed.

| Same imposed drop | Throughput | Peak cell speed | What to look for |
| --- | ---: | ---: | --- |
| Open reach | 29.88 | 1.44× | Gentle bends at the banks |
| Island | 22.91 | 2.18× | Two branches and an isolated, still pool |
| Narrow gap | 18.69 | 4.11× | Faster local flow despite lower overall throughput |
| Dam | 0 | 0 | No transport across the barrier |

The 92 × 40 synthetic grid passed 12 cases covering four geometries and three drive settings. Summed bank flux was zero by construction. Absolute inlet/outlet mismatch stayed below 0.000003 in model units. The speed unit is the speed in a straight unobstructed channel under the same drop. This model excludes inertia, wakes and vertical transport. Its converged solve is a reference for testing a cheaper GPU approximation.

### Port the behavior in three steps

1. **Find a driver.** `block.101` currently groups water and bubble columns. Split those in the probe and test whether surface height gradients, water states or the flowing texture orientation reliably identify direction. Calibrate against placed streams in all four directions. On a flat stretch, borrow direction only from a connected, verified flow source within range. Leave unsupported patches still apart from wind and rain. A separate artistic river drift can be explored later.
2. **Constrain it.** Derive a 2D field for the visible connected water surface with a height and confidence per cell. Reject blends across incompatible elevations, banks and stacked pools. Handle vertical falls separately. Test 2, 4 and 8 bounded relaxation sweeps with warm starts only on unchanged world cells. Reject stale history after edits, camera jumps and dimension changes. Compare arrows, bank flux and direction against the study. Reject a solution that changes direction when the camera rotates or drags foam through a post.
3. **Show it.** Advect a sparse foam tracer first. Stop the backtrace at invalid faces. Break up foam where flow shears, gather it along converging seams, then let it decay. Feed velocity to short ripples and surface detail in `water.glsl`. Preserve independent wind swell, underwater absorption and rain impacts. Keep the simulation continuous and apply the selected 16×16 grid to the visible effects. Filter distant glitter to avoid flashing. Test caustic motion against the same slopes.

Use the three ocean references as separate checks. The sandy shelf needs readable depth, the pier needs broken square highlights, and the storm needs long dark troughs with sparse torn whitecaps. A uniform belt of white along every block fails all three.

## 04 — Give block lights direction and occlusion

The supplied blocklight lab compares one lamp across a voxel grid. Its most useful idea is to evaluate light where a surface needs it and measure where the resulting shadows fail. Its single-thread browser measurements cannot tell us the GPU cost of many lamps, overlapping pixels or a moving camera.

**First experiment.** With one stationary lantern, compare the current scalar `hnBlockLight(light.x)`, analytic attenuation with a bounded voxel line-of-sight walk, and a small finite emitter with multiple visibility samples. Offset each receiver along its geometric normal. Use source radius to bound near-field intensity. Test visibility before adding diffuse or specular illumination. Keep ambient bounce separately measurable. Blend the modeled component against the current lamp term by confidence so both paths never pay out full energy together.

**Second experiment.** Bin distinct emitters near each receiver, try a cap of two and four, and record overflows. Stabilize selection at equal distances. Give warm lanterns and blue soul lights different emission colors. Treat continuous lava as connected emitting patches to avoid hundreds of competing point lights. Handle unknown geometry conservatively. Show raw visibility, fallback weight and selected lights in separate debug views.

| Test | Promotion rule |
| --- | --- |
| Solid wall, corner and buried source | Zero direct leaks through known solid cells. Count leakage separately from indirect fill. |
| Wall with gaps, doorway and pillar | Compare to an independent hard-ray reference. Flag visibility ≥ 0.25 in full shadow or < 0.25 in full light. |
| Six pinhole directions | Compare beam width and mean absolute visibility error against a many-ray sphere reference. Check directional bias and edge softness. |
| Lamp exits the frame, blocks change, camera crosses a chunk | No abrupt loss within valid coverage, stale shadow or visible swap between emitters. |
| Dense cave, glass, foliage and a lava shore | Measure missed lights, false occlusion, memory and p95. Test transmissive cases separately from opaque walls. |

### Where radiance cascades belong

Use [Orion Reed’s radiance experiments](https://github.com/OrionReed/radiance) as a reason to make transport inspectable. I interpret HRC as [Holographic Radiance Cascades](https://arxiv.org/abs/2505.02041). The paper demonstrates 2D illumination. [Adrian Margel explains the scaling problem in 3D](https://adrianmargel.ca/projects/holographicRadianceCascades/).

Start in one horizontal cave slice. Compare ordinary radiance cascades and HRC with the same emitters, thin walls and a ray reference. Save the contribution of each distance interval, angular resolution, transmission and storage. Score hard shadow error separately from diffuse bounce. Compare with simple neighbor propagation at equal time and memory. A single slice cannot establish correct transport between floors. Only try a small 3D volume if the 2D result wins on leakage and cost, then test stacked caves and tall doorways against Preview 04's screen-space indirect pass. Retire overlapping contributions before combining them. Keep HRC out of the critical path.

## 05 — Build depth in the air, lava and sky

Use the two tower plots as an experimental method. Lock the camera, animation seed, exposure and weather. Render an isolated tower and repeat with a neighboring tower, from the side and behind, with sunlight alone and with skylight. Save linear radiance before film and bloom. Subtract the isolated frame from the paired frame, mask changed silhouettes and plot a signed difference at a fixed scale. Report the rim, sheltered notch and core separately. Repeat across paired seeds and report a 95% interval over independent pairs. Check for a plausible change in shadow and bounce. The plots provide no target magnitude for Minecraft.

| Scene | Next visible change | What would make me reject it |
| --- | --- | --- |
| Golden savanna canyon | Integrate height-dependent dust along the view ray, using the same sun visibility and sky fill as the terrain. Keep warm light shafts between ridges and cooler shade beneath trees. | A flat yellow cast, glowing shadowed cliffs, fog on the hand or a bright seam at the horizon. |
| Nether basin | Separate magma blocks from lava in `block.properties`. Use slower broad convection on lakes, downhill striations on falls and dark fractured crust at cool margins. Let exposed molten regions drive local light and sparse embers. Prove Nether geometry coverage independently first. | Entire cave washes orange, cool crust emits as strongly as the cracks, or turning away extinguishes the glow. |
| End skyline | Establish the large apricot limb, indigo nightside, layered violet island haze and small companion first. Give the rounded-square rings thin gaps and a cast shadow. Then add differential cloud drift, a faint comet and localized lightning with a slow decay. | Ring shimmer, a hard atmospheric outline, illegible chorus silhouettes, full-screen flashes or changes to the user's chosen planet shape. |

Preserve the High default, five quality tiers, 16×16 effects, curved cubes and optional photographic treatment. Scale sample counts, spatial extent and update cost independently of art direction. Validate motion with film and grain off first, then check the selected film stock.

## Development tools and when to use them

| Reference | Decision for Halcyon Native |
| --- | --- |
| [Pyxis](https://github.com/Luna5ama/Pyxis) | Use its emphasis on measured GLSL optimization and offline image comparison. Extend the existing review page with signed differences and worst frames. Change one pass at a time. |
| [Agent Skills](https://github.com/addyosmani/agent-skills) | Use a short written hypothesis, fixed fixture, acceptance criteria and rollback for each experiment. Keep the project’s existing review guide authoritative. |
| [Viewfinder](https://github.com/xirreal/viewfinder) | Its pass timings and attachment inspection would help isolate the pool. The reviewed README lists 26.1–26.3. Keep the current 1.21.11 harness until a compatible build is verified separately. |
| [nsight-gpu-trace](https://github.com/xirreal/nsight-gpu-trace) | Use for analysis if a compatible trace and matching Nsight installation exist. Check capture coverage before attributing a stall. Start with GL timestamps. |
| [irisim](https://github.com/Jiyath5516F/irisim) | Trial synthetic buffer dumps, invalid-number checks and small deterministic fixtures in isolation. Cross-check pass ordering and material IDs in live Iris. Software timings cannot establish RTX performance. |
| [Strepitus](https://github.com/Luna5ama/strepitus) | Consider a visual noise study for torn foam, cloud bands and cooling lava. Compare tiling, temporal aliasing and texture bandwidth before adding any independently authored assets. |
| [MakeUp Ultra Fast](https://github.com/javiergcim/MakeUpUltraFast) | Take the public feature list as a performance design prompt. Measure each optional effect with its cost removed, keep all dimensions usable and preserve art across tiers. No shader implementation or assets are needed. |

**Next session.** Reproduce the pool timings, build the pier fixture, then capture a material slice at four headings. Save the best view, the worst failure and raw timings alongside the exact test build. Only then decide whether geometry coverage supports the current solver.


## Feature queue after Preview 07

| Area | Current Native path | Next test |
| --- | --- | --- |
| Voxel lighting and GI | Experimental colored direct light, six-step emissive flood field and screen-space diffuse exchange | Benchmark the direct and flood terms independently. Compare HRC in a separate slice against a ray reference before committing volume bandwidth. |
| Screen-space shadows and SSRT | Depth-checked screen-space reflection rays and short contact rays applied to a separate direct-light buffer | Test thin foliage, offscreen misses and depth-aware upsampling at all three effect resolutions. |
| Materials | LabPBR terrain plus vanilla materials, depth-checked refraction, absorption, and Snell's window | Check hardcoded metals, normal-map handedness, and parallax against an authored resource-pack scene. Expand material routing beyond terrain. |
| Atmosphere and sky | Volumetric haze and shafts, curved-cube and spherical End planets | Compare clouds and rain at fixed camera and weather. Use motion and HDR comparisons to check stability. |
| Camera and output | Tone mapping, eye-based or center-weighted metering, sharpening-free silhouette smoothing and debug views | Add exposure history with cut detection. Measure render-scale compatibility with Iris and test small-screen UI and particles before exposing a resolution control. |


## Render roadmap after the shadow and water pass

| Workstream | Working foundation | Next build and acceptance test |
| --- | --- | --- |
| Direct light and ambient | Shadow-map filtering, receiver-plane bias, variable penumbra on Iris hardware samplers, contact shadows, screen-space occlusion, voxel colored lights, LabPBR specular and terrain subsurface tint | Separate directional sky and block-light terms from local bounce. Blend vanilla levels and directional transport by confidence. Recheck thin foliage, sun at the horizon, bright lamp apertures, and fully enclosed caves. |
| Screen-space and world-space transport | Depth-checked SSRT, short-range screen-space diffuse exchange, voxel occupancy and emissive flood propagation | Build hierarchical depth with disocclusion validity, then add diffuse ray tracing and ray-budget controls. Keep offscreen radiance explicitly sourced by sky, probes or voxels. Test SSPT at increasing reach and bounce count with the same materials, compare against a high-sample reference, then introduce variance-guided spatial and temporal filtering. Test resets after cuts, rain, flowing water, moving entities and dimension changes. |
| Radiance research | Bounded voxel field and repeatable occlusion fixtures | Compare a radiance cascade and HRC slice against flood fill and a ray reference. A 2D result cannot establish 3D cost or correctness. Add reservoir reuse only once hit validity, weight accounting, and temporal rejection have a verified baseline. [HRC paper](https://arxiv.org/abs/2505.02041) · [SVGF paper](https://research.nvidia.com/labs/rtr/publication/schied2017spatiotemporal/) · [ReSTIR GI paper](https://onlinelibrary.wiley.com/doi/full/10.1111/cgf.14378) |
| Water and molten surfaces | World-aligned wave shading, visual current vectors, caustics, refraction, absorption, Snell's window, falling-water detail and lava material response | Separate the long-wavelength geometry displacement from small normal detail. Use a shared displacement for the visible surface, shadows, transmitted ray, and caustics. Drive rivers by verified slope and connectivity, leave standing water wind-responsive, and add ocean choppiness. Prove shore seams, underwater exits, stacked water, and chunk edges. Give lava a separate slow field with a cooling crust and gravity-aligned flow. |
| Reflections | Depth-checked screen-space reflections plus sky fallback | Give opaque rough materials a depth-checked screen and environment resolve using authored roughness and Fresnel. Add probe or reflection captures under measured memory and update budgets. Test missing screen donors, offscreen lamps, water, metal, and wet rock. |
| Atmosphere and weather | Haze with directional shafts, rain impacts, glossy wet surfaces, and biome water color | Define Rayleigh, Mie and absorption coefficients in linear HDR and share transmittance across surfaces, sky and water. Add local light injection to fog, wind-driven slanted rain, terrain-driven puddles, and consistent splash growth. Compare dry/wet biomes, a storm horizon and a lit cave. |
| LOD and compatibility | Native Iris rendering paths for vanilla terrain | Test Distant Horizons and Voxy on separate pinned versions. Give each distant solid and translucent pass matching transforms, depth ordering, water, fog and atmosphere. Check the vanilla-to-LOD seam during motion and underwater. Keep both experimental until independent live fixtures pass. [Iris Distant Horizons integration](https://shaders.properties/current/reference/mod-support/distant_horizons/) · [Voxy's Iris pipeline integration](https://github.com/MCRcortex/voxy/blob/dev/src/main/java/me/cortex/voxy/client/iris/IrisVoxyRenderPipelineData.java) |

Keep settings that affect style independent from quality budgets. Record per-pass GPU timings, peak VRAM, reference stills and short moving clips before extending ray count or range.
