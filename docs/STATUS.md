# Halcyon Native Preview 31

[Vanilla Ultra and Natural in game](../out/Styles.html) · [Four styles offscreen](../out/StyleStudies.html) · [In-game End](../out/play-161/frames/archipelago.png) · [Round planet study](../out/orbit-round.png) · [Terrain notes](LAND.md) · [Map sources and prompts](ORBIT_TEXTURES.md) · [Reproduce](PLAYTEST.md#style-comparison) · [Local test archive](../out/previous/preview31.zip)

## Defaults and compatibility

The new requested default supersedes the earlier High startup setting. Clean installations pair Vanilla Ultra with Max, including 10,240² shadows, full resolution contact shadows, mesh displacement, eight wave layers and fine procedural surfaces. LabPBR is enabled. Lower the profile to High first if GPU memory or frame time is tight. The four cost profiles remain independent of the style slider. Choosing one restores spiral indirect lighting. Temporal experiments, flashes, exposure effects and other optional artistic choices keep their own switches. Saved overrides can start in Custom.

The density cap applies to terrain material samples and water, wetness and ice grids. It preserves mesh continuity and keeps plant cutouts, small modeled joints, view-dependent lighting, particles, and the End sky independent of the terrain grid. The GPU test reads 16 sample positions across a 64-pixel tile and preserves the lower 8-sample water option. Natural lets the original map coordinates through. Nocturne and Golden Hour use separate shadow and highlight treatments.

## In game

Runs 161 and 162 used the same ZIP, driver, camera positions, 8 chunks, manual metering, and Daylight film in an isolated Minecraft Java 1.21.11 client with Iris 1.10.6-vibris.3. The only difference in settings was style. Both runs used Max. The [material wall](../out/play-161/frames/courses.png) and [underside](../out/play-161/frames/underside.png) are new views. The wall shows separate moss patches and rough cobbled deepslate alongside two wood species. Both exposed horizontal logs retain a lower surface. Compare the [Vanilla Ultra collar](../out/play-161/frames/collar.png) with the [Natural collar](../out/play-162/frames/collar.png) to see the difference in pigment resolution. Both runs reported 361,614 tessellation evaluations in the meadow.

GPU times below are median / p95 milliseconds for 96 stationary draws at 2560 × 1440 on an RTX 3070. Other shader validation ran concurrently. These figures document the workload only. Do not infer a style speed difference, movement stability, or the cost of a fully loaded 192-block shadow range.

| Style | Meadow | Vault | Caldera |
| --- | --- | --- | --- |
| Vanilla Ultra | 30.672 / 32.575 | 26.254 / 28.177 | 10.365 / 12.386 |
| Natural | 31.853 / 34.906 | 27.448 / 29.099 | 10.322 / 12.242 |

Run 163 used the same ZIP on Potato with five Overworld views. Iris confirmed the preset. It reported zero meadow tessellation evaluations, 3.081 / 4.519 ms in the [meadow](../out/play-163/frames/wildflowers.png) and 5.335 / 7.115 ms over the [ocean](../out/play-163/frames/ocean.png).

## Renderer checks

- The six PNGs are separate maps. The first gas deck lost too much of the cool belt against the bright material. The correction uses the map's blue excess to reveal deeper methane jets through the high clouds. The sphere and rounded cube both pass the original warm and cool coverage bounds. Median linear sky luminance in the offscreen horizon probe was 0.00062. The bright and dark deck samples for the rounded cube were 0.2082 and 0.0035.
- Earlier test planes assumed local lighting and reflection volumes were disabled. Explicitly isolating their inputs restored the plane tests. The full client kept the Max volumes active. The updated suite passed 273 regression tests and 15 build checks. The 41 focused test invocations overlap with the regression suite. Five standalone scenes and the round-planet study rendered. The test DOM checked all 25 comparison scenes and 16 offscreen style frames.
- The 264-file ZIP has SHA-256 `e7f2db0d8c9df0367067d297fc4cbc3be18ad299af59620b10c461050572ec86`. The generated shader tree has SHA-256 `89ba751ab6f0536f9d00ea1662eb0652cf176c2904dc4cd8149d5373d4c73149`.
- Iris recognized 73 controls and four profiles. The 16-configuration validation covered the defaults, the four quality tiers, the additional style settings, three range checks and combined and diagnostic variants. NVIDIA 617.42 linked 821 program instances with 503 unique links. The saved overrides plus their four profile selections added five cases with 321 program instances and 297 unique links. No changes were made to the shader source after Iris preprocessing. A separate default Distant Horizons check linked 69 programs. No Distant Horizons game traversal was run.
- NVIDIA reported the tessellation control warning about potentially unset levels. Invocation zero initializes all three outer levels and the inner level used by triangles. The active tessellation counts, oblique underside raster tests and inspected client views give coverage for this driver.

## Remaining checks

Inspect a natural woodland in motion with a mapped resource pack. Leaf details flutter on the original surfaces. New forked branches depend on adjacent leaf cells in the support volume and lack separate shadow geometry. Test the transition beyond 11 blocks, roofed stumps, long view distances, shader reload memory and non-NVIDIA hardware. Keep the earlier Nether traversal check open.

---
# Halcyon Native Preview 30

[Compare all four presets](../out/Quality.html) · [High and Max](../out/QualityHighMax.html) · [Previous High and current High](../out/QualityBaseline.html) · [Test archive](../out/previous/preview30.zip) · [Reproduce the study](PLAYTEST.md#quality-presets)

## Presets and manual controls

Iris offers Potato, Medium, High and Max. High retains the previous defaults. Each row sets the same 29 options, including the optional expensive passes, so that choosing Potato after Max clears them. Selecting any preset restores the standard spiral indirect light mode. Custom values for atmosphere, film, exposure, sky shape and the surface grid remain independent. Saved combinations outside the four rows can show up as Custom.

The settings audit covered 71 existing options. It retained every listed value, revised 27 ranges, and added Light Shaft Strength. Exposure now moves by quarter stops from −3 to +3 EV. Focus spacing is finer near the camera. Long Exposure offers 1 to 60 seconds. Shadow distance advances one chunk at a time from 48 to 256 blocks. The shorter sample counts use fine steps, and long ray marches use wider steps. The [preset table](../README.md#preview-30) lists the actual budgets.

**Lighting** separates the brightness of the direct light scattered in air from the sample count that resolves its shadows. **Rendering Quality** includes shadow resolution, range and filtering. At 10240² Max uses 6.25 times the texels of High. Lower the resolution if memory is limited. The 192-block shadow distance leaves more texels per block than High at 128. Only loaded chunks contribute terrain.

## What the game showed

Five camera poses cover open water, a quarry, a snowy ledge, a meadow and a backlit woodland. The [first Max trial](../out/play-154/frames/wildflowers.png) exposed an unwanted blue sheen. Rough turf inherited the sharp grazing reflection of a polished surface. The [correction](../out/play-157/frames/wildflowers.png) attenuates that lobe with roughness while retaining conductor reflectance. Median display RGB in columns 1200–1419, rows 480–561 changed from 79, 104, 121 to 46, 63, 46. Preview 29 High measured 47, 64, 49. The GPU fixture checks the same angle across 100 roughness values for a dielectric and a metal.

The first four trials used runs 153–156. Runs 157–160 use one corrected archive. The separate control, run 152, used Preview 29 High. All runs used the same isolated Minecraft Java 1.21.11 driver, Iris 1.10.6-vibris.3, manual exposure, Daylight film and eight chunks. The single option Iris reports beyond the preset is the fixed meter. Compare 96 stationary GPU draws per scene at 2560 × 1440 on the RTX 3070. Captures are 1600 × 900.

| Run and profile | Meadow median / p95 (ms) | Ocean median / p95 (ms) | Meadow tessellation evaluations |
| --- | --- | --- | --- |
| 152 · Previous High | 11.747 / 13.741 | 13.382 / 15.574 | 321375 |
| 158 · Potato | 3.004 / 4.350 | 4.798 / 7.014 | 0 |
| 159 · Medium | 7.115 / 9.048 | 9.221 / 10.997 | 0 |
| 160 · High | 11.343 / 13.058 | 12.243 / 14.303 | 321375 |
| 157 · Max | 26.351 / 28.425 | 31.319 / 34.525 | 321375 |

The game reported the expected profile for each run. These are short, stationary tests. Animated waves, foliage and machine load vary. They do not measure travel through new chunks, full shadow range with a long view distance, or behavior on integrated graphics. High is the starting point for daily play. Max prioritizes visual detail and turns on experimental voxel light and local reflections.

## Verification

- The pack passed 14 build checks. The regression suite passed 256 tests. The 39 focused scripts overlap with that suite. The sky and water checks include 2–24 cloud samples, the zero-step reflection fallback, 48 reflection steps, 1–8 wave layers and 40 indirect samples. In the synthetic shadow test, the 36-tap filter widened from 1.25 texels at contact to 4.53 at the far blocker distance. Zero, normal and doubled shaft strength left optical transmission unchanged.
- Five standalone scenes and the cascade study completed. The High storm frame matched Preview 29 across all 11,059,200 display channels. The air benchmark ran during parser work, so its timings are unsuitable for drawing performance conclusions.
- The Iris parser caught a reserved identifier in the first reflection correction. Renaming the variable fixed that build. The tested 253-file ZIP has SHA-256 `59d71b5109ac454af7a92ff725a43dec55e7841e006d9db27fbbd538a45c9f94`.
- The generated shader tree has SHA-256 `562b8bf9dbc53a8d71369205795284faa019bf72b7286f42c27fe5670d641a8f`. The Iris parser checked 67 configurations. The NVIDIA 617.42 driver linked 1,284 program instances with 502 unique links. These checks covered every active program for the defaults, all four presets, combined settings and three slider boundary cases. The rest focused on Overworld terrain and water, Nether terrain, resolve and compute programs. No shader source was changed after preprocessing. The separate Distant Horizons default check linked 61 programs.
- The existing 28 saved overrides remained valid. The driver linked the saved combination and each preset with these preferences applied, totaling 321 program instances and 297 unique links. The tested Preview 30 package remains a local baseline for the follow-up style work.
- A scripted test verified all seven comparison pages, including the five scene buttons per page, image paths, split and zoom controls.

## Next checks

Measure GPU memory, frame times and lighting leaks when switching from Max to Potato and back in a world with a long view distance. Repeat the low settings on integrated graphics. The natural Nether traversal from Preview 29 remains open.

---
# Halcyon Native Preview 29

[Compare Preview 28 and 29](../out/Nether.html) · [Lava lake](../out/play-150/frames/lake.png) · [Two lanterns](../out/play-150/frames/litVault.png) · [Lights removed](../out/play-150/frames/darkVault.png) · [Lighting controls](LAND.md) · [Test archive](../out/previous/preview29.zip)

## What changed in the Nether

In Preview 28 a soul lantern could be blue while the stone below stayed brown. The light map supplied strength but lost the color and extent of the source. Preview 29 keeps the scalar response for distance, adds cool ambient light above and a warmer return from below, and records nearby emitters and solid terrain in the vertex pass. A seed pass and eight propagation steps feed the exposed face of each block. The default haze samples the same colors along the ray up to the first opaque depth. The indirect light diagnostic includes the surface contribution.

The lava surface uses moving cooling plates, pressure from expanding pockets and channels of fresh melt. Slopes carry the pattern downhill with a bounded time blend. Falls draw the crust into descending strands. Magma blocks keep their mineral pattern anchored to the rock. Run 149 exposed a mirrored stream on the return face of the rear fall and too many bright smooth bands. Run 150 varies the flow with both horizontal coordinates and interrupts the bright channels with darker fragments. The game still determines the shape and speed of the liquid blocks.

## In-game evidence

Runs 148 and 150 used the same constructed basalt delta, fixed camera poses, eight chunks and manual Daylight exposure. Select **Moving crust** for eight samples from each build. The time slider shows each capture's offset. The particle positions and exact phase vary across runs. On the 1600 × 900 captures, sample two floor rectangles spanning rows 650 to 759 and columns 225 to 464 or 1135 to 1374. Median display RGB values are rounded per channel.

| Run | Under soul lantern | Under warm lantern | Left after removal | Right after removal |
| --- | --- | --- | --- | --- |
| 148 · Preview 28 | 26, 19, 19 | 49, 38, 31 | 21, 15, 17 | 23, 17, 19 |
| 150 · Preview 29 | 41, 53, 67 | 81, 70, 64 | 28, 30, 39 | 30, 33, 43 |

The blue and amber pools go away when their sources disappear. The floor pattern remains visible with both lanterns gone. In the lake view, compare the lower right basalt shelf and the vertical streaks on the left fall.

| Run | Caldera median / p95, ms | Lake median / p95, ms |
| --- | --- | --- |
| 148 · Preview 28 | 5.273 / 7.361 | 9.882 / 11.745 |
| 150 · Preview 29 | 5.813 / 7.801 | 5.296 / 7.807 |
| 151 · Preview 29 with four overrides | 6.870 / 8.922 | 6.335 / 8.168 |

[Run 151](../out/play-151/frames/lake.png) used Fractured Crust, 0.5 Lava Radiance, LabPBR enabled on stock resources and 22 indirect samples. The film and exposure stayed fixed. The lava retained its dark crust, the two illuminated floor samples stayed within one display level per channel of run 150, and the samples after removal matched run 150.

Measurements use an RTX 3070, 96 stationary draws at 2560 × 1440 per scene after warm-up. Results vary with system load. The earlier run 149 recorded 10.799 and 10.227 ms medians during other work. These samples show that both scenes ran in real time on this machine. They cannot isolate the cost of the volume or predict frame times during traversal.

## Build evidence

- The [isolated client](../out/play-150/results.json) ran Minecraft Java 1.21.11 with Iris 1.10.6-vibris.3. The final 253-file archive has SHA-256 `a1a1a468fc9c99196fb48709f48cc45976c25fd0083036a241814487bff9802d`. The generated shader tree has SHA-256 `80b269309d8db739b621ca28c32090dc95bb65000bb5b5c0e407ba21d515a26d` over sorted relative paths, a zero delimiter and file bytes per entry.
- The installed Iris parser processed 65 configurations. Each was checked for the expected program set. The NVIDIA 617.42 OpenGL driver linked all default programs, then the affected programs in the other cases, totaling 816 instances and 206 unique links. The separate Distant Horizons default check linked 61 programs. Sources were unchanged after Iris preprocessing. The driver tests cover compilation and linking. The playtests used normal terrain distances.
- The pack passed 13 packaging checks, 253 regression tests and 39 focused script runs, with overlap between the latter two groups. Five offscreen scenes, the cascade study and the air benchmark also ran. The Overworld storm comparison with Preview 28 had zero changed display channels. The local split viewer passed a scripted test of six views, time samples, zoom and split controls.
- [Lava checks](../tools/lava_checks.py) cover moving crust, downward motion, static magma, clock wrap, heat range and authored colors. [Lighting checks](../tools/nether_light_checks.py) cover the block ramp, ambient direction and material response. [Volume checks](../tools/nether_volume_checks.py) cover source colors, removal, open space, a wall and camera motion. The first offscreen test bound both images to the same unit. Explicit image bindings in the test separated the two buffers before repeating the checks.

## Next check

Record a camera turn near a portal, a warped forest and a partially hidden lavafall. Sources and walls outside the submitted terrain can disappear from the 64 × 32 × 64 volume. A portal drawn after the opaque pass may never seed the grid. Check light loss and leaks during traversal before extending the radius. No world edits, fluid simulation changes or extra block light levels are part of the shader.

---
# Halcyon Native Preview 28

[Compare Preview 27 and 28](../out/Relief.html) · [LabPBR and round planet](../out/ReliefDetail.html) · [Terrain and sky guide](LAND.md) · [Test archive](../out/previous/preview28.zip)

## What to inspect

In [Root collar](../out/play-146/frames/collar.png), follow the grain around the right buttress. In [the first trial](../out/play-145/frames/collar.png), each root used a fixed pigment and two straight segments formed each blade. The result left an abrupt pale triangle against the darker trunk and grass bent at a sharp elbow. The revised strips unwrap the parent bark, bury the tip and sample the same surface detail as the log. Three segments curve each blade. A support test rejected roots over a missing bed after the first geometry probe caught an overhang.

The [masonry view](../out/play-146/frames/masonry.png) shows raised faces and recessed courses in five materials. The revised material reduces wear and micro-normal strength at the shoulders. The original support-gap check on [the stripped log](../out/play-146/frames/roots.png) still reports zero blue sky pixels, using the same rectangle as Preview 27.

In [End islands](../out/play-146/frames/archipelago.png), the near rings sweep below the lower deck and a cyclone rolls into the brighter upper bands. The [round view](../out/play-147/frames/archipelago.png) uses the same camera. The giant uses perspective with a fixed astronomical distance. The lower atmosphere and upper bank are procedural layers, with a short volume integration for the dust between the cloud tops and the viewer. The default leaves lightning off. The offscreen test samples the rise and fade of a localized discharge.

## Measurements

The 23 fixed cameras use eight chunks, manual exposure, Daylight film and the 16 × 16 grid. The [standard trial](../out/play-146/results.json) and [settings trial](../out/play-147/results.json) use the same archive. The second enables LabPBR with the stock resources and changes the End to Round with Gas Giant Lightning on. The captures are 1,600 × 900. The RTX 3070 measurements use 96 stationary frames at 2,560 × 1,440 after warm-up. Each comparison has 23 matched pairs.

| Scene | Preview 27 median | Preview 28 median | Preview 28 p95 | Preview 28 p99 | Settings trial median |
| --- | ---: | ---: | ---: | ---: | ---: |
| Wildflowers | 10.971 ms | 18.536 ms | 20.791 ms | 21.563 ms | 19.606 ms |
| Vault | 7.439 ms | 16.390 ms | 19.404 ms | 19.663 ms | 17.744 ms |
| Caldera | 5.096 ms | 5.402 ms | 7.755 ms | 9.775 ms | 10.540 ms |

The meadow went from 296,837 tessellation evaluations to 321,327. GPU utilization was 81–84% between the first client and the standard trial during short probe and build work. During driver linking with the test game closed, [18 samples at one-second intervals](../out/linkload28.csv) ranged from 7% to 80% GPU utilization and averaged 66%. The first trial measured medians of 10.884, 13.078 and 10.734 ms. The varying machine load and different settings prevent a clean estimate of the incremental cost. Frame times in a full forest and a dense settlement need separate trials.

The [terrain benchmark](../tools/terrain_bench.py) draws 256 faces in a 16 × 16 grid using the archive's tessellation stages, a small test fragment shader and a 512 × 512 target. Run `python -B tools/terrain_bench.py --baseline out/previous/preview27.zip` to compare the two builds and bypass the geometry stage on the current build as a control. Timing rotates the order across 40 samples after eight warmups. Each sample averages six draws. These [GPU times](../out/terrain_cost28.log) exclude game lighting and the rest of the frame.

| Grid | Preview 27 median | Preview 28 without geometry stage | Preview 28 median | Preview 28 p95 |
| --- | ---: | ---: | ---: | ---: |
| Turf | 0.021 ms | 0.024 ms | 0.143 ms | 0.147 ms |
| Stone brick | 0.038 ms | 0.046 ms | 0.971 ms | 1.152 ms |
| Clay brick | 0.038 ms | 0.063 ms | 1.575 ms | 2.191 ms |
| Rock | 0.025 ms | 0.027 ms | 0.147 ms | 0.199 ms |

The geometry stage processes every tessellated triangle, including walls where it emits no vegetation. Dense close masonry paid the largest cost. **Materials → Surface Depth → Parallax Occlusion** avoids the mesh pass and its extra roots and blades. Isolating vegetation from the rest of the mesh is the next optimization to test.

## Validation and limits

The [archive checks](../out/pack28b.log) covered 12 cases. The 242-file ZIP has SHA-256 `71099ff7f217bfc46afcad16c2cfdcc498a29110233186d93cabb1feb8b315bb`. Rebuilding from the staged Git index reproduced it byte for byte. The [full suite](../out/full28final.log) passed 246 tests. All 37 focused scripts completed, including the [root and grass draws](../out/root_mesh28final.log), [terrain seams and displacement](../out/terrain_mesh28final.log), [LabPBR channels](../out/material28final.log) and [planet checks](../out/sky28final.log). The [five scenes](../out/study28final.log), [cascade study](../out/cascade28final.log) and [paired fog benchmark](../out/bench28final.log) also ran. The storm control had zero changed display channels.

The [Iris matrix](../out/matrix28final.log) parsed 60 configurations. The NVIDIA driver linked 204 program instances with 161 distinct links. This covered all defaults, the solid terrain program wherever enabled, and selected terrain, shadow and End programs across five quality tiers and option combinations. The separate [Distant Horizons check](../out/matrix28final-basic.log) linked all 52 default programs offscreen.

The MintRay-Lab install matches the tested ZIP. Iris still selects Halcyon Native. Both the Iris configuration and saved options kept their original hashes. The [Preview 27 backup](../out/previous/2026-12-27_15-34-18_628858cbf388.zip) matches the previous install.

The raised mesh runs on nearby solid Overworld faces with optional Iris tessellation. Collision and the directional shadow caster retain their original geometry. Thin roots and blades can look angular or shimmer near the fade. The nearby soil map infers completely buried supports. Player-built posts on soil can grow roots. Imported LabPBR maps were tested with synthetic GPU fixtures. Sparse maps can escape the center and hit tests. Water and clear ice use dedicated optics. No third-party texture pack or long camera walk was tested.

**Next experiment.** Fly from ground level to overhead beside a double trunk on a ledge. Compare supported and unsupported root tips, shadows, grass and flower coverage through their distance transitions. Then repeat with a custom atlas containing a mapped log cap and a sparse height tile. Time the same route against Preview 27 with the GPU otherwise idle.

---

# Halcyon Native Preview 27

[Compare all 23 views](../out/Grain.html) · [Root collar](../out/play-144/frames/collar.png) · [Brick wall](../out/play-144/frames/masonry.png) · [Wildflowers](../out/play-144/frames/petals.png) · [Flower shapes](../out/play-144/frames/clusters.png) · [Materials guide](LAND.md) · [Tested ZIP](../out/previous/preview27.zip)

The oak and poppy view exposed three problems. A square skirt joined the tree to the ground, flower silhouettes followed the texel grid and the brick wall lost its joints at close range. Mesh Displacement now defaults on. Nearby native logs have curved cross sections, actual bark displacement and a widening foot over dirt and grass. The roots on the ground and fringe on the bark are shading. Bricks share a staggered joint pattern across blocks with separate clay, stone, cracked, mossy and deepslate finishes. Eligible exposed edges on other full blocks use material-specific normal bevels. Fourteen flower variants use curved surfaces intersected on the original plant planes.

## What changed during review

In [the first trial](../out/play-140/frames/roots.png), rounding exposed an opening beneath stripped oak. The volume could not distinguish a buried support from air. The caster now records which end faces exist and leaves a covered joint square unless the root mesh spans it. In the 1,600 × 900 capture, count pixels with B ≥ R + 16 and B ≥ G + 7 in columns 1060–1449 and rows 550–689 of **Bark and roots**. The count fell from 1,428 in trial 140 to zero in [the final capture](../out/play-144/frames/roots.png). The upper stripped join retained a 0.90% local brightness excess using the Preview 26 five-row method restricted to columns 1254–1509, against 1.36% in run 142.

The first flower trial had a hollow allium and square foliage. The inner umbel now fills the center. Two crossed planes share the stem and leaf shapes. The [tulips](../out/play-144/frames/tulips.png) show the spread of the basal leaves from above. Look for the lily's hanging bells, the orchid's side sprays, the torchflower spike and the dark rose in Flower shapes. The nearby square smoke particles are the game's wither rose effect.

## In-game measurements

[Preview 26](../out/play-142/results.json) and [Preview 27](../out/play-144/results.json) used the same isolated 1.21.11 driver, fixed meter, Daylight film, 16 × 16 grid and eight chunks. Both used mesh displacement, enabled explicitly in the baseline. The meadow counter recorded 280,353 and 296,837 tessellation evaluations respectively. Each timing covers 96 stationary frames at 2,560 × 1,440 on the RTX 3070. Captures are 1,600 × 900. The linked viewer passed all 23 navigation, image, zoom and split checks.

| Scene | Preview 26 median | Preview 27 median | Preview 27 p95 | Preview 27 p99 |
| --- | ---: | ---: | ---: | ---: |
| Wildflowers | 8.576 ms | 10.971 ms | 12.802 ms | 13.882 ms |
| Vault | 6.979 ms | 7.439 ms | 9.712 ms | 10.675 ms |
| Caldera | 5.336 ms | 5.096 ms | 6.981 ms | 7.295 ms |

The [earlier run](../out/play-143/results.json) recorded medians of 11.182, 8.438 and 5.583 ms respectively. This pair measures the overall change in these scenes. It does not isolate the cost of one material, compare against the old parallax default or predict performance in a dense forest. The camera study does not test movement through the distance transition.

## Validation and limits

The 237-file ZIP has SHA-256 `628858cbf388eea163a3f54b735352c550c32c18dcdaa602aed93ed6899f6750`. A clean build from the Git index reproduced the exact bytes. Its only difference from the archive in run 143 is one removed blank line at the end of `flowers.glsl`. The [archive checks](../out/pack27c.log) passed all 12 cases. All [236 regression tests](../out/full27final.log) and the individual GPU checks passed. They include mixed stripped and unstripped joints, end caps, hidden supports, the root fade, oblique views across all five masonry materials, flower coverage and matching shadow silhouettes. The [paired atmosphere study](../out/bench27final.log) found no display RGB differences in its isolated scene.

The [Iris matrix](../out/matrix27c.log) parsed 60 configurations of the run 143 archive. The NVIDIA driver linked all default programs, the enabled tessellated solid pass throughout the matrix and the selected terrain and shadow variants across five tiers and feature controls. This covered 183 program instances and 153 unique links. A [separate default Distant Horizons case](../out/matrix27c-basic.log) linked 52 programs. These are offscreen checks. The in-game route used the native renderer. Local captures and logs under `out/` stay outside Git.

Native log shaping and the flower profiles require LabPBR Materials off. Existing overrides take priority. Mesh displacement requires optional Iris tessellation and does not alter collision or the log shadow caster. Narrow joints can lose geometric depth at mesh boundaries. The flower planes still supply depth, so extreme angles can clip parts of a blossom. Each plant returns to its sprite at 10.8–12 blocks. Tall and unmapped flowers keep their original shapes.

**Next experiment.** Walk around a double trunk and a flower bed at sub-block height, then rise to an overhead view. Compare a bare post, a hidden support, a hanging log and the same scene with LabPBR enabled. Repeat through a 15-block approach with fixed light and measure transient gaps, contact shadows and the flower transition.

---
# Halcyon Native Preview 26

[Inspect the join](../out/Woodgrain.html) · [Fixed frame](../out/play-138/frames/roots.png) · [Preview 25 frame](../out/play-136/frames/roots.png) · [Tested ZIP](../out/previous/preview26.zip)

A pale horizontal stripe crossed the stripped oak on the right of **Bark and roots**. Choose **Stripped join** to see it. The old wear mask brightened every block boundary under a broad stain by as much as 23% in linear albedo. The stripe survived the mesh and zero-indirect controls. The surface sampler and weathering pass now use the same continuity rule. Log sides, stone and sand skip the artificial rim. Cut ends and boards retain edge wear. The fix leaves lighting, film, texture filtering and the depth modes unchanged.

At Y = 67 the isolated [GPU test](../tools/land_surface_checks.py) reproduced a 22.1% excess on stripped oak before the change. The test samples a solid face across a join with full access to the sky. It checks bark and stripped wood on all three axes and checks that grain contrast survives.

In the 1,600 × 900 client image, compare the five-pixel strip around y = 119 − round(8 × (x − 1254) / 332) for x = 1254 through 1553 against strips 13 pixels above and below. The mean display luma at the join went from 75.25 against 67.60 nearby to 68.24 against 67.39. The local excess fell from 11.32% to 1.25%. These numbers describe this view in display space. The remaining gentle brightness variation follows the underlying wood and light.

The 232-file ZIP has SHA-256 `4feea9402cd2d4c26b343e60942208eabe216a818d409ab110a5f66b834eb92c`. The [isolated client](../out/play-138/results.json) completed 18 shots in three dimensions with the same camera driver, exposure and Daylight stock as run 136. The viewer passed its scene, zoom and split checks. The findings cover stationary images. Animated foliage, weather and particles can differ between runs.

All 11 archive checks and [210 regression tests](../out/full26final.log) passed. The [Iris and driver checks](../out/matrix26final.log) parsed 58 configurations. The driver linked all programs for the default and the affected terrain and continuity consumers in the remaining cases, covering 222 program instances and 151 unique links. The default Distant Horizons case linked 51 programs separately. The non-default configurations were checked offscreen. Evidence under `out/` is local.

---
# Halcyon Native Preview 25

[Compare 18 scenes](../out/Grounded.html) · [Compare parallax and mesh](../out/GroundedDetail.html) · [Controls and limits](LAND.md) · [Repeat the run](PLAYTEST.md#land-and-light) · [Tested ZIP](../out/previous/preview25c.zip)

The 232-file, 4,077,211-byte native archive has SHA-256 `14ae57566143c0077f6815c838388da712e1ac2bd6b65229a540f02844da5a30`. Evidence under `out/` is local. High retains the 16 × 16 water grid, rounded cube sky, baked Foundry fields and Natural microstructure. Surface Depth starts on Parallax Occlusion. Select Mesh Displacement for geometric relief on nearby solid Overworld terrain.

## Reading the captures

The isolated Minecraft 1.21.11 client ran Iris 1.10.6-vibris.3 and Sodium on the RTX 3070. [Preview 24](../out/play-131/results.json), [Preview 25 parallax](../out/play-136/results.json) and [Preview 25 mesh](../out/play-135/results.json) used the same driver, poses, eight chunks, fixed exposure and Daylight film. Weather commands match, animation phases can differ. All three local viewers passed a scripted check of scene selection, original image paths, zoom controls and split states.

- [Bark and roots](../out/play-136/frames/roots.png) shows a darker ridged oak widening at its foot. The stripped post stays straight. Compare the two horizontal joins on the [old oak](../out/play-131/frames/roots.png). The strongest mean absolute row differences dropped from 5.16 and 7.74 to 1.52 and 2.19 on a scale of 0–255. Nearby median differences stayed close at 1.22 and 1.56 before, 1.29 and 1.63 after. This checks those two seams only. To repeat, take display RGB luma with weights (0.2126, 0.7152, 0.0722), x = 450 through 649 and rows within 12 pixels of y = 136 − round(0.018 × (x − 450)) and 410 + round(0.015 × (x − 450)). Average each absolute adjacent-row difference over x.
- [Wildflowers](../out/play-136/frames/wildflowers.png) shows sharper tips, intact stems and separated poppy edges. Some daisies have conspicuously square centers. Close flowers still reveal their crossed cards. Both terrain and shadow draws use the sprite contour.
- [At the sand line](../out/play-136/frames/verge.png) shows grass breaking across stone and sand mixing into turf. The 512 KiB material volume needs nearby surfaces in the shadow pass. Some straight edges still show regular tufts. Roots and edge blades are surface shading. The trunk flare changes vertices and can also affect a constructed post on soil. LabPBR disables the flare and root traces.
- [Material study](../out/play-136/frames/samples.png) includes mineral inclusions, textiles and natural ground. The new families estimate surface parameters. Coverage is incomplete and custom sprite layouts can defeat the defaults.
- In the first mesh trial the program compiled but the client reported zero evaluations. A dedicated Overworld solid pass fixed routing. [An intermediate build](../out/play-134/frames/quarry.png) showed diagonal shadow bands. Recovering the original plane for shadow lookup removed them in the [final mesh run](../out/play-135/frames/quarry.png). The meadow probe counted 280,353 tessellation evaluations in mesh mode and zero in parallax. The geometry keeps shared tile edges fixed. Shadow casters and collision still use the game surface.

## Light and validation

Directional filtering uses blocker separation and apparent source size to soften edges. Near contact keeps a narrow antialiasing filter. Ambient fill follows surface orientation. Diffuse transport limits bright samples, accounts for the reflecting surfaces and checks for occlusion. Mapped local lights and held lights retain approximate visibility. Offscreen tests exercise a colored donor, a dark surface and an intervening wall. Small lamps have a separate emission marker from lava. The old lamp fixture expected zero in all four channels and was corrected to check zero RGB and the new tag.

The pack passed 11 archive checks. The Iris parser and NVIDIA driver linked 2,884 program instances across 56 cases, with 1,045 unique programs across all five quality tiers, three dimensions and branch extremes. Both mesh cases linked all four terrain stages. A separate default Distant Horizons configuration linked 51 programs. These link tests do not cover in-game behavior of every configuration. The [driver logs](../out/matrix28.log) and [Distant Horizons log](../out/matrix28-basic.log) are local.

All [208 regression tests](../out/full28.log) passed, including the original open-water mesh checks and a separate four-test [terrain mesh suite](../out/terrain_mesh28.log). The [High shadow probe](../out/shadow28.log) measured a transition from 10% to 90% in 1.25, 2.44 and 2.88 shadow texels at blocker gaps of 0.25, 3 and 7.5 blocks. The [offscreen studies](../out/study28.log), [cascade sweep](../out/cascade28.log) and [atmosphere benchmark](../out/bench28.log) completed. The isolated sky and terrain samples reported zero optical depth differences for sea, pine and alpine air.

The [lighting control](../out/GroundedLight.html) changes only the local indirect sample count from 14 to zero in the [same build](../out/play-137/results.json). This switches off both local bounce and its contact occlusion. In Across the floor, the 28 × 10 area at (1018, 418) beside the pillar averaged RGB (64.38, 77.53, 94.15) with the pass and (67.86, 81.71, 99.27) without it. A patch of the same size on open floor at (1018, 580) changed by at most 0.06 of 255 in any mean channel. This demonstrates local darkening in the capture. The isolated transport test checks the color return separately.

## Stationary cost on the RTX 3070

GPU milliseconds for the median / 95th percentile over 96 stationary 2,560 × 1,440 draws after 24 warm-ups. These are individual sessions. The 1,600 × 900 stills are a separate capture.

| Scene | Preview 24 | Preview 25 parallax | Preview 25 mesh |
| --- | ---: | ---: | ---: |
| Wildflowers | 7.135 / 9.517 | 8.702 / 11.238 | 9.734 / 12.282 |
| Vault | 5.922 / 7.879 | 7.288 / 9.440 | 7.856 / 10.431 |
| Caldera | 5.021 / 7.849 | 6.032 / 8.048 | 6.184 / 8.010 |

With local indirect samples at zero, medians were 8.355, 7.266 and 6.197 ms respectively. The differences change sign across runs, so these figures cannot establish the pass cost on their own. The default has a measurable cost over Preview 24 in all three scenes. Repeat in reverse order, then isolate shadow filtering and the material volume before increasing sample counts. Still open are a mixed-resolution authored LabPBR walk and a long moving grazing-angle test. The stationary scenes cannot establish temporal stability.

---
# Halcyon Native Preview 24

[Compare 14 scenes](../out/Foundry.html) · [Foundry source and controls](FOUNDRY.md) · [Repeat the run](PLAYTEST.md#land-and-light) · [Native ZIP](../out/previous/preview24final.zip)

The 223-file archive has SHA-256 `304ffa381263ad2d3532d572c4b02a7c4c6e752db28182b134178b8481ad93a9`. Preview 24 ships a 1,024 × 1,024 RGBA8 atlas of original terrain fields. Baked is the new default for **Foundry Materials**. The Procedural option keeps the Preview 23 path. High, Natural microstructure, the 16 × 16 grid, rounded cube planet, water and clouds are unchanged. Blood runs only at authoring time. The toolchain stays outside the 4,061,334-byte ZIP. Evidence under `out/` is local.

## What changed in game

The isolated Iris client used matching camera positions, weather commands, eight chunks, fixed exposure and Daylight film. The [Preview 23 baseline](../out/play-125/results.json) and [Preview 24 run](../out/play-127/results.json) share the same scene driver. The viewer checked the match and a script exercised all 14 scene buttons and three split settings. Chrome loaded both original frames and kept all seven close-ups aligned at 1,440 × 950 and 390 × 844. Individual animation phases can differ.

- In the quarry, compare the [old logs and stone](../out/play-125/frames/quarry.png) with the [new ones](../out/play-127/frames/quarry.png). Timber carries longer splits, cut faces retain growth rings, and stone has broken joints with small chips. The upper edge of the upright post and the pixelated lantern still give away the block geometry.
- The [first bake](../out/play-126/frames/wildflowers.png) had a woven pattern on sunlit grass. Independent leaf bearings and curvature replaced it in the [second bake](../out/play-127/frames/wildflowers.png). The flowers retain their crossed mesh. The [first quarry](../out/play-126/frames/quarry.png) also showed regular polygons, so the second bake interrupts more of the seams.
- In the [fixed display regions](../out/regions24.log), average RGB over the right stone face changed from (132.6, 133.2, 129.9) to (132.7, 133.2, 129.9). The 95th percentile of adjacent horizontal luminance differences rose from 8.00 to 13.72 on stone and 4.86 to 6.00 on sand. This measures local contrast. Visual quality still needs judging in motion.

The [same ZIP with Foundry set to Procedural](../out/play-128/results.json) completed the full route. [Compare the setting](../out/FoundryDetail.html) with Baked on the left and Procedural on the right. The [mean absolute differences](../out/control24.log) between Preview 23 and this control were 0.95–1.23 RGB levels in the three quarry regions and 1.08–2.56 on the two turf patches, on a scale of 0–255. These are separate sessions. The synthetic missing-texture test isolates the fallback without animation or game noise.

## Cost on the RTX 3070

The [isolated surface test](../out/surface-bench27.log) fills a 2,560 × 1,440 target with one material and alternates treatment order. Values are median GPU milliseconds over 96 draws per setting. It excludes geometry, shadows and post-processing. The first column runs the procedural code path compiled into Preview 24.

| Surface | Procedural | Baked Natural | Baked Fine |
| --- | ---: | ---: | ---: |
| Granite | 0.3062 | 0.2796 | 0.3041 |
| Timber | 0.3574 | 0.2744 | 0.3011 |
| Turf | 0.3430 | 0.2765 | 0.3011 |
| Sand | 0.2949 | 0.2714 | 0.2939 |
| Petals, unchanged control | 0.1234 | 0.1280 | 0.1224 |

In-game stationary GPU measurements below show median / 95th / 99th percentile in milliseconds after 24 warm-ups and 96 timed draws at 2,560 × 1,440.

| Scene | Preview 23, run 125 | Preview 24, run 127 |
| --- | --- | --- |
| Wildflowers | 7.917 / 10.078 / 12.248 | 6.524 / 8.755 / 9.310 |
| Vault | 6.011 / 8.362 / 10.720 | 5.762 / 8.153 / 9.029 |
| Caldera | 5.210 / 7.136 / 8.190 | 4.901 / 7.071 / 8.130 |

The integrated server logged tick delays. The sessions ran sequentially and system load varied. These measurements cannot establish a general frame rate improvement. The extra raw texture costs 4 MiB before any driver overhead.

## Verification

[Blood](../out/blood24.log) passed four tests, check, lint and release compilation. Two fresh bakes matched the checked-in file byte for byte. All [185 regression tests](../out/full27.log) and [10 pack checks](../out/pack24final.log) passed. [Terrain probes](../out/surface27.log) checked tile isolation, fallback, axis orientation, distant camera stability and the end of the detail fade. The focused lighting, material, sky and optical suites passed separately. [Offscreen studies](../out/study27.log), [cascade tests](../out/cascade27.log) and [atmospheric comparisons](../out/bench27.log) completed.

[Hardware checks](../out/matrix26.log) passed 53 cases with 2,735 program instances and 1,034 unique driver links. The five quality levels, Foundry Off and Fine, LabPBR and relief bypass were included. The [Distant Horizons default](../out/matrix26-basic.log) linked 51 programs. The captures used ordinary terrain. A true mixed-resolution resource pack, a long continuous cliff and a moving grazing-angle pass remain open tests.

The staged tree rebuilt the exact tested ZIP. The MintRay-Lab installer verified the installed archive and [backed up Preview 23](../out/previous/2026-12-27_12-50-46_554556838265.zip). Iris selection and saved options stayed unchanged.

# Halcyon Native Preview 23

[Compare the 14 scenes](../out/Realism.html) · [Surface controls](LAND.md) · [Repeat the run](PLAYTEST.md#land-and-light) · [Native ZIP](../out/previous/preview23final.zip)

The 222-file archive has SHA-256 `554556838265a803d1fcfba9e2cc94ec02ebf989158bcdcad60d31e35064223a`. Evidence under `out/` is local. The shader uses the game's existing textures and meshes. High, the 16 × 16 water grid and rounded cube planet are unchanged. Terrain Microstructure starts on Natural. The water and cloud algorithms have not changed. The Daylight print affects the whole view.

## Matched game scenes

Runs [122](../out/play-122/results.json) and [124](../out/play-124/results.json) compare the exact Preview 22 and 23 archives. Both ran the same scene driver in isolated Iris clients at eight chunks, fixed Daylight exposure and identical poses and weather commands. Animation phases can differ. The comparison generator verified those settings. A local script exercised every navigation button and all three split presets, including the pairing of all 28 original frames.

- **Quarry.** Look at the post and the cut end of the fallen log [before](../out/play-122/frames/quarry.png) and [after](../out/play-124/frames/quarry.png). Bark follows the tree's axis. End grain appears on cut logs, with all-bark wood excluded. The rock on the right changed from mean display RGB (131, 133, 131) to (133, 133, 130). The 95th percentile of absolute horizontal differences in display luma rose from 4.0 to 8.1 levels. This measures local contrast, including noise.
- **Wildflowers.** [Before](../out/play-122/frames/wildflowers.png) and [after](../out/play-124/frames/wildflowers.png) show the new nearby leaf and flower coverage. The green-minus-red difference on the shaded ground dropped from 34.9 to 17.6 display levels. Fine strokes cross the underlying grass texture. The original crossed plant planes, block outlines and lantern texels are still visible.
- **Caldera.** [Before](../out/play-122/frames/caldera.png) and [after](../out/play-124/frames/caldera.png) show smaller hot channels between cooler rafts. The fire sprite and square ash particles are still present.
- **Archipelago.** [Before](../out/play-122/frames/archipelago.png) and [after](../out/play-124/frames/archipelago.png) show the darker side of the planet and more transparent rings. In the upper right, the average sky patch changed from (52, 35, 76) to (6, 8, 15). [Fixed regions and measurements](../out/regions23.log)

Run 121 was a working version. Run 123 exposed a truncated axis filter. The corrected mappings passed the new state tests and run 124 logged no block-map or shader parsing errors. GPU checks also caught a very faint underside fissure and an interpolation difference in stationary magma. Both were corrected. The original grid-pair assertion runs with microstructure off and its companion checks sub-grid detail with it on.

## Performance and verification

Each cell shows median / 95th / 99th percentile in milliseconds over 96 stationary GPU draws after 24 warm-ups, at 2560 × 1440 on an RTX 3070.

| Scene | Preview 22, run 122 | Preview 23, run 124 |
| --- | --- | --- |
| Wildflowers | 12.457 / 14.825 / 15.321 | 15.635 / 19.575 / 29.211 |
| Vault | 10.070 / 12.067 / 14.350 | 12.318 / 15.704 / 17.445 |
| Caldera | 7.536 / 9.225 / 11.068 | 10.026 / 11.928 / 15.378 |

The GPU was already around 80% busy between runs. The integrated server also logged tick delays during the test. Preview 22 alone measured 6.003 ms in the earlier meadow run 119 and 12.457 ms in run 122. These sessions cannot isolate a whole-game cost or establish a steady frame rate. Repeat in both orders on an idle device and check the meadow's slowest frames before increasing the default.

[The isolated material benchmark](../out/surface-bench25.log) alternates the order of Off, Natural and Fine, measuring 96 draws each with one close material occupying the full screen. Against Off, Natural added 0.246 ms for granite, 0.294 ms for timber or turf, and 0.079 ms for petals. Fine added 0.301, 0.338, 0.347 and 0.079 ms respectively. This omits shadows, geometry, overdraw and post-processing. Use `python -B tools/surface_bench.py` to repeat.

All [182 tests](../out/full25.log) and [seven archive checks](../out/pack23.log) passed. The focused lighting, material, sky, terrain, thermal, motion and optical tests passed separately. [Study renders](../out/study25.log), [cascade measurements](../out/cascade25.log) and [paired atmospheric probes](../out/bench25.log) completed. The near and distant tests cover a synthetic camera shift and 131,072-block repeat. They cannot verify every resource pack, every view distance or temporal stability during a real walk.
The [hardware matrix](../out/matrix25.log) passed all 51 cases including the five quality levels, mapped materials with Fine or Off, and the relief bypass. It covered 2,637 program instances and 1,028 distinct driver links. The [Distant Horizons default](../out/matrix25-basic.log) passed 51 more links. This tests compilation and linking. The comparison captures used ordinary terrain.

The staged sources rebuilt the exact game archive. The installer verified the MintRay-Lab copy, [retained Preview 22](../out/previous/2026-12-27_11-50-28_0f14f785f66c.zip) and left Iris selection and saved options unchanged.

# Halcyon Native Preview 22

[Land and light guide](LAND.md) · [14 paired views](../out/Land.html) · [Detail comparison](../out/LandDetail.html) · [Eclipse and torches](../out/Transit.html) · [Repeat these tests](PLAYTEST.md#land-and-light)

The [220-file archive](../out/previous/preview22.zip) has SHA-256 `0f14f785f66ca74e9de481171684d4d4d1d00dba987553a401fb8362d4d6fab8`. This independent build leaves the water and cloud algorithms in place. High, the 16 × 16 grid and the rounded cube sky remain the starting choices. Eclipse and stylized optics start off. Paths into `out/` point to local evidence.

The [game-tested ZIP](../out/previous/preview22-game.zip) had SHA-256 `7a6407b003315703a2d942c6c6890942b6cca2314ae62d5ee9e79e90774fe298`. A file-by-file comparison confirmed the release ZIP removes only one trailing blank line from `shaders/lib/orbit.glsl`. Runs 118–120 and the full matrix used the game-tested ZIP. All [170 tests](../out/ship22.log), seven archive checks and [49 default links](../out/ship22link.log) passed on the release archive. The staged sources rebuilt it byte for byte. MintRay-Lab received the ZIP alongside the other packs. The active Iris selection and saved settings are unchanged. The installer retained a verified [Preview 21 backup](../out/previous/2026-12-27_02-17-06_4b8617a97bde.zip).

## What changed in play

- Look along the [quartz floor](../out/play-119/frames/sunpatch.png). Blue, yellow and red window light is visible on the ground. Displayed means in three fixed patches on runs 113 → 115 were (194,188,179) → (109,143,175), (206,198,188) → (192,186,104) and (202,195,185) → (179,105,118). The strip between them remained within one code value per channel. [Fixed regions](../out/lighting22.log)
- Compare [flowers under trees](../out/play-119/frames/wildflowers.png) and [a cave](../out/play-119/frames/vault.png). The motion tests check shared wind and anchoring. Separate stills cannot prove that crowns and shadows stay in lockstep throughout a walk.
- Inspect [the lava fall](../out/play-119/frames/caldera.png) and [the island](../out/play-119/frames/archipelago.png). Heat selects cracks along the basalt. The satellite and ring projection follow a prescribed orbit. The shaft beside the planet helps show the separation between sky and terrain.
- The [events run](../out/play-120/results.json) uses day 4 and the Cinema lens. Look for [the corona](../out/play-120/frames/totality.png), [exposed rock at dawn](../out/play-120/frames/dawnFrost.png), [the desert floor](../out/play-120/frames/dunes.png) and [two lights underground](../out/play-120/frames/bothHands.png). Run 118 exposed an unsupported bed of sand. That capture was rejected. Run 120 uses a sandstone foundation.

## Cost on the test machine

Stationary 2560 × 1440 GPU draw times in milliseconds on an RTX 3070, driver 617.42. Eight chunks, Daylight film, fixed exposure, 24 warm-ups and 96 timed draws per scene. Each table cell gives median / p95. These measurements exclude simulation, startup and presentation.

| Scene | Preview 21 · 113 | Candidate · 115 | Detailed · 116 | No particles · 117 | Final · 119 |
| --- | --- | --- | --- | --- | --- |
| Meadow | 5.390 / 7.198 | 5.962 / 7.892 | 6.237 / 8.211 | 5.718 / 7.684 | 6.003 / 7.904 |
| Vault | 4.387 / 6.435 | 4.822 / 7.060 | 5.273 / 7.549 | 4.706 / 6.490 | 5.053 / 6.759 |
| Caldera | 3.182 / 5.335 | 3.556 / 5.538 | 3.958 / 5.645 | 3.372 / 5.338 | 3.540 / 5.573 |

Runs 113, 115, 116 and 117 share a driver hash. The two local land comparison pages use these matched captures. The candidate had hash prefix `f569ec4a9166`. The final pack limits green oxidation to unwaxed copper, widens the angular region around the passing limb and smooths the sand animation clock wrap. The [final run](../out/play-119/results.json) used the expanded test driver. Its fourteen poses, biomes, chunks and overrides match 113.

Final medians increased by 0.613, 0.666 and 0.358 ms versus 113. The highest detailed vault sample percentile, p99, rose to 12.135 ms in 116. Standard measured 8.264 ms in 115 and 7.187 ms in 119. Keep detailed mode optional and repeat in reverse order before attributing that tail to any one setting. A single stationary run cannot establish a stable gameplay frame rate.

## Verification

The [hardware sampler matrix](../out/matrix24.log) linked 2,490 program instances across 48 configurations, including the five quality tiers and both celestial silhouettes. The driver linked 1,006 unique programs. A [separate Distant Horizons default](../out/matrix24-basic.log) linked 51 programs. The [pack checks](../out/pack22.log) cover the generated archive and rollback.

[All 170 tests](../out/full24.log) and the seven archive checks passed. The 22 targeted checks, [five offscreen scenes](../out/study24.log) and [cascade benchmark](../out/cascade24.log) completed. In the [paired offscreen storm](../out/bench24.log) the measured changes for resolve, water and lens were +1.53%, +0.58% and +6.29%. Treat these as a comparison of that setup only.

One standalone optics repeat initially saw a red residual of 0.000426 through a solid dam. Reading the driver uniforms showed both 3D images bound to unit zero in the standalone wrapper. The harness now assigns explicit units 0 and 1 and checks six-step propagation distance. Twelve repeats passed with the driver reporting distinct units. The pack's compute source is unchanged. The renderer also passed the original atmospheric transmission check after reducing excess cave extinction, and exact totality now bypasses inverse-cosine rounding.

In run 120 the mean displayed RGB was (5,7,10) with no item, (43,33,29) with a torch, (34,35,43) with the soul torch and (48,43,47) with both. Both hands took 5.328 ms at the median and 7.338 ms at p95. The no-item view also contains sculk. The two land pages and the event page passed navigation and split controls in a test DOM. All 68 embedded images matched the source PNGs.

**Next checks.** Walk a lit pillar past both edges of the screen, swap handedness and compare moving shadows. Test long-distance vegetation, biome transitions, Voxy and live Distant Horizons terrain. Check the pack on another GPU family. Surface wear, short-range particle movement, depth-based occlusion, heat and orbit shadows have the limits in [the feature guide](LAND.md). No long-duration gameplay frame rate is inferred from the stationary benchmark.
# Halcyon Native Preview 21

[14 weather pairs](../out/Weather.html) · [6 film pairs](../out/Camera.html) · [4 shutter pairs](../out/Trails.html) · [Shot list](WEATHER_SKY_PHOTOGRAPHY.md) · [Repeat the route](PLAYTEST.md#weather-and-camera-comparison)

The final [207-file archive](../out/previous/preview21final.zip) has SHA-256 `4b8617a97bde087373ebdb9de015c41f92712c157ee6ce86aac3266cf2f0e0e1`. Links into `out/` point to local evidence.

## What to look for

* **Clearing shower.** Face east with the sun low behind the camera. Compare [Preview 20](../out/play-106/frames/lastRain.png) with [Preview 21](../out/play-108/frames/lastRain.png). The primary bow breaks where the rain loses light. The outer bow is faint. A separate angular sweep checks that its colors reverse. Turn west to see [the cloud edges above the lanterns](../out/play-108/frames/backlight.png). Some thin edges still show a fine pattern at oblique angles.
* **Moonless coast.** A dark channel runs through [the star field](../out/play-108/frames/darkCoast.png). Warm dust and cool light show through openings in the clouds. A full moon reduces the contrast. Compare [the old dots](../out/play-106/frames/whitecaps.png) with [light moving through broken foam](../out/play-108/frames/whitecaps.png). Bioluminescence follows the water displacement and crest activity. Calm water and distant fragments stay dark in the isolated test.
* **Tripod.** Compare [the average](../out/play-110/frames/whitecaps.png) with [Light Trails](../out/play-111/frames/whitecaps.png). Intense glints survive longer in the picture. Very close points can leave dotted tracks as the crest moves between samples. The test clock freezes the stars. The [pier](../out/play-111/frames/lanterns.png) provides a static subject next to moving water. The existing 32-bit shutter history holds the encoded radiance and actual elapsed time. The optional response allocates no additional target.

Runs 106 and 108 share their driver and effective settings. Run 109 bypasses Film Camera. Runs 110 and 111 isolate the one-second shutter response. All use eight chunks, Smooth water, manual exposure and bioluminescence. The pack still opens on High with the 16×16 grid, Eye Light and both Bioluminescence and Light Trails off. The 48 embedded images matched their source PNGs byte for byte. All 24 buttons and three split positions per scene passed a test DOM check. Animation phases differ between launches.

The comparison archive `01d70748ad099507661d85ed25eceee8b8f091d8284565b45ce90cab0fd9dc1d` precedes a correction confined to diagnostic 20 in `temporal.frag.glsl`. A ZIP content comparison found only that conditional change. With Light Trails active, the Air Extinction view had shown the encoded shutter input. It now reads the original texel. The GPU regression checks that 0.20 remains 0.20 and that the history written is identical to the standard view.

## Real-time measurements

Stationary GPU draw time in milliseconds on an RTX 3070 with driver 617.42, 2560 × 1440, 96 samples per view after 24 warm-ups. Captures use 1600 × 900. The rain timing is the **full shower**. The partial rainbow is a separate frame as the weather clears. These figures exclude simulation and presentation.

| Scene | Preview 20 median · 106 | Preview 21 median · 108 | Preview 21 p95 · 108 | Film off median · 109 | Linear shutter median · 110 | Light Trails median · 111 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Clear afternoon | 6.936 | 7.501 | 9.318 | 6.779 | 8.271 | 8.036 |
| Full rain | 8.379 | 8.790 | 11.229 | 8.567 | 10.133 | 9.841 |
| Moonless coast | 6.049 | 6.007 | 8.745 | 5.752 | 7.018 | 6.749 |

The two daytime medians increased by 0.565 and 0.411 ms. Night tails rose from 7.656 to 8.745 ms at p95 even though the night median was similar. A single launch per setting cannot rank the two shutters by speed. The [frozen storm](../out/bench23.log) used alternating build order. The lens pass went from 0.885 to 0.993 ms and water from 1.861 to 1.919 ms. Resolve was within 0.2%. Changes in this synthetic view need separate live checks.

The final ZIP completed [run 112](../out/play-112/results.json) with 16 chunks, the 16×16 grid, manual metering and bioluminescence. Afternoon, full rain and moonless coast measured **7.751 / 9.759 / 6.913 ms** at the median and **10.579 / 12.788 / 9.252 ms** at p95. These are stationary test-world views. The grid and view distance both changed from run 108. See [daylight](../out/play-112/frames/cumulus.png) and [night](../out/play-112/frames/darkCoast.png).

## Verification

Seven archive checks and 135 regression tests passed. The separate lighting, optics, ice, reflection, transport, sky, shadow, lamp, contact, air, crest, rainlight, night, lens and temporal fixtures passed. The five offscreen scene studies and cascade benchmark completed. For a warm print beside a white source the [lens test](../out/lens23.log) measured RGB 0.175/0.113/0.091 at the dark edge versus neutral 0.123/0.123/0.123 in linear light. A low per-channel cutoff corrected a trace of red on the blue-only control.

The [driver matrix](../out/matrix23.log) linked 2,245 program instances across 43 configurations, 822 unique links. The [Distant Horizons default](../out/matrix23-basic.log) linked 51 programs. Live distant terrain, Voxy, other GPU families, moving high-altitude cloud edges and live shutter resets across resizing and dimension changes remain open.

Installed in MintRay-Lab with the archive hash verified. The Iris selection and saved pack settings retained their previous hashes. [Rollback to Preview 20](../out/previous/2026-12-27_01-15-12_ec8041feb368.zip) matches the previous installed ZIP. The Testing instance shader selection was untouched.

**Next scene.** Pan over a fog bank below a sunlit ridge. Keep exposure fixed, compare the thin cloud pattern at nine and twelve steps and measure frame-to-frame variation. Then test a [glory in lit mist](WEATHER_SKY_PHOTOGRAPHY.md#1-a-shadow-on-the-clouds) with and without a real shadow caster.

# Halcyon Native Preview 20

[31 landscape pairs](../out/Landscapes.html) · [12 water grid pairs](../out/Surface.html) · [Repeat the comparison](PLAYTEST.md#landscape-comparison) · [Build the pack](../README.md)

Links into `out/` open local evidence. The [207-file archive](../out/previous/preview20.zip) has SHA-256 `ec8041feb368edeb5d1a2cee705ddeb0c794a1d951a49c4a521e7797e1b375ac`.

## Evening light and the frozen coast

At time 11100 [the previous ocean](../out/play-97/frames/oceanSunset.png) still had a blue sky and a white sun path. [The new view](../out/play-102/frames/oceanSunset.png) has an amber horizon under rose cloud and a warmer path across the swell. The low sky from (500, 295) to (950, 345) changed from mean display RGB 219/220/229 to 231/199/181. The change comes from the solar tint, sky scattering and cloud light in `math.glsl` and `sky.glsl` before the display curve.

On [the ridge](../out/play-100/frames/ridge0.png) sunlight picks out snow above cooler, deeper shadows. In [the channel](../out/play-100/frames/coast180.png) pale seams branch through cyan walls. At coastal tick 240 the red channel standard deviation on the ice wall rose from 27.5 to 39.3 over (900, 200) to (1450, 600). Both measurements use the original 1600 × 900 frames with the bottom and right bounds excluded. `relief.glsl`, `block.properties` and the terrain pass add snow grain, wind crust, stone layers and glacier seams. `light.glsl` changes the clear direct beam, canopy fill and backlit leaves. Packed and blue ice remain opaque. Their diagonal texture still repeats up close.

## Open water

`water.glsl` uses the horizontal displacement gradient of the existing swell to locate compressed fronts. `surf.glsl` stretches broken foam along the wave. Look at the [Smooth sunset](../out/play-103/frames/oceanSunset.png) for the narrow reflection and the green face under the white lip. [The low storm view](../out/play-103/frames/stormLow.png) shows a remaining problem. Square splash particles sit above the smooth water and the cloud edges still look soft. Swell height, the default 16×16 grid and the High preset are unchanged.

The landscape comparison pairs Preview 19 with 20 on the ocean (97 → 102), ridge and coast (95 → 100), and inlet (98 → 101). The two flights match at all 482 recorded poses and biomes. Runs 102 and 103 differ only in Surface Pixel Grid, with mesh displacement at 100%. All seven runs use the same camera driver, fixed exposure, film off and eight chunks. Animation phases differ between launches. All 86 embedded PNGs matched their source captures byte for byte. Both embedded scripts passed a syntax check. In a test DOM all 43 scene buttons loaded their corresponding image pair and the three comparison controls set the expected split. The landscape viewer rejected a changed grid and the surface viewer rejected a different archive.

The [ocean clip](../out/play-104/Ocean.mp4) shows the Smooth setting with the standard displacement. Run 104 recorded the open sea, overhead view, storm and low storm. The [encoded clip](../out/reel22.log) contains 240 distinct frames at 1600 × 900 over 11.91 seconds. Within each shot, playback intervals differ from the recorded timing by less than 1 ms. Median capture spacing was 51 ms with a maximum of 68 ms. Capture runs on the simulation tick. Keep it separate from frame time comparisons.

## Frame times

Stationary GPU draw times in milliseconds on an RTX 3070 with driver 617.42 at 2560 × 1440. Each run measured 96 draws after 24 warm-ups.

| Scene | Preview and run | Median | p95 | Maximum |
| --- | --- | ---: | ---: | ---: |
| Inlet | 19 · 98 | 14.258 | 15.688 | 20.567 |
| Inlet | 20 · 101 | 15.222 | 17.162 | 18.408 |
| Ocean | 19 · 97 | 16.866 | 20.038 | 20.537 |
| Ocean | 20 · 102 | 17.808 | 20.313 | 32.328 |
| Ocean, Smooth | 20 · 103 | 17.766 | 19.873 | 20.702 |

On the default grid the inlet median rose 6.8% and p95 rose 9.4%. The ocean median rose 5.6% and p95 rose 1.4%. The GPU was already busy before testing. When background load dropped, [another run on the default grid](../out/play-105/results.json) measured 8.662 ms median, 10.290 ms p95 and 11.362 ms maximum. The 32.328 ms maximum did not recur. [GPU samples](../out/gpu22.csv) show variable load. Repeat both builds in both orders on an idle machine before drawing performance conclusions.

## Verification and next checks

The [first attempt](../out/lighting22pre.log) failed the horizon test. The largest step in linear luminance on a sun-facing wall was 0.002465 against a limit of 0.002452. Extending the direct beam ramp to a solar Y of 0.195 brought that step down to [0.001386](../out/lighting22b.log) at the original test settings. The change across the light direction switch was 0.000001. The solar color test checks the direction of the warm sky and its response to rain.

The [offscreen comparison](../out/bench22.log) returned identical bank optical depths in all 12 cases. In the frozen storm the median display channel dropped from 0.396 to 0.355. Averaging the two launch orders gave +9.99% for resolve, −3.98% for water and −2.27% for the lens pass. Resolve changed from 9.05 to 14.94 ms in the first order and from 14.75 to 11.24 ms in the reverse comparison. The spread limits what can be inferred about the cost of the new cloud shading.

- [Seven archive checks](../out/pack22.log) and [123 regression tests](../out/full22.log) passed, including the installed Voxy interface check. The [driver matrix](../out/matrix22.log) passed all 41 configurations with 2,141 program instances and 814 unique links. All [51 Distant Horizons programs](../out/matrix22-basic.log) linked. A live distant terrain comparison is still outstanding.
- Lighting, optics, ice, reflection, transport, sky, shadow, lamp, contact, air and crest checks passed separately. In [the synthetic breaking crest](../out/crest22.log), strong foam covered 43.63% of the patch and open cells covered 37.77%. These are measurements of the fixture. Actual coverage changes with sea state. [Five scenes](../out/study22.log) and the [cascade study](../out/cascade22.log) also rendered.
- A clean export of staged files reproduced the tested archive byte for byte. The installer replaced only the native pack in MintRay-Lab. The [backup](../out/previous/2026-12-27_00-36-26_b95a639aa55c.zip) matches Preview 19. The Iris selection and saved options kept their original hashes.
- Next, isolate splash particles from the rain streaks and from other particles in the low storm shot. Compare sheltered water with open swell beside the ice, then traverse the upper cloud belt in both directions.

# Halcyon Native Preview 19

[Compare ten in-game views](../out/Flight.html) · [Repeat the flights](PLAYTEST.md#natural-biome-flight) · [Build the pack](../README.md)

Links into `out/` refer to local artifacts. The [207-file archive](../out/previous/preview19.zip) has SHA-256 `b95a639aa55c7d5a3c114bbd65c39f21a5e6912aa061f0af6dcaf989bc756799`.

## Frozen coast

In [Preview 18](../out/play-93/frames/coast240.png), the ice face on the right has almost the same blue across its full width. [Preview 19](../out/play-95/frames/coast240.png) gives it patches of denser cyan and pale veins. At [tick 180](../out/play-95/frames/coast180.png), frosted upper faces stand out against the darker sides. At tick 240 the mean display RGB of the wall rectangle from (900, 200) to (1450, 600), excluding the bottom and right bounds, changed from 116/144/190 to 89/155/183. Weather and wave phases vary between launches.

Procedural Terrain Relief changes the color, surface slope, roughness and directional scattering of solid Overworld ice. The texture underneath is still visible, including the repeating diagonal pattern up close. Packed and blue ice remain opaque. The shader estimates a path length from frost and surface variation. It has no measurement of ice thickness. Authored LabPBR materials take precedence. Ordinary and frosted ice keep their existing refraction.

## Two natural biome crossings

[Baseline 93](../out/play-93/results.json), [candidate 95](../out/play-95/results.json) and [diagnostic 96](../out/play-96/results.json) matched at 482 camera poses and biomes. Both legs used unedited terrain, clear weather, time 10400, High, a 16×16 water grid, eight chunks and fixed exposure with film disabled. The viewer pairs five 1600 × 900 frames on each leg. All 20 embedded PNGs match the originals. The curves use a separate run of diagnostic 19.

| Leg | Observed boundary | Largest raw step | Largest smoothed step |
| --- | --- | --- | --- |
| Ridge | Snowy taiga to jagged peaks at tick 78 | Mountain 255/255 at 78 | Mountain 12/255 at 79 |
| Coast | Grove to snowy taiga at 43, stony shore at 88 and frozen ocean at 151 | Woodland 204/255 at 88 | Woodland 10/255 at 89 |

These are differences between adjacent samples across six biome weights. They measure the input to the fog model. The largest gap between diagnostic samples was 292 ms at coastal tick 132, outside the crossings. Readback, simulation and screenshot work are included. The [log](../out/flight19.log) cannot establish rendering speed or rule out a visual hitch. The two legs have separate starting points.

## Reflected weather

Reflected clouds, rain and fog used the camera's horizontal position even on distant waves. Both water paths now start weather sampling at the surface hit. Direct sky and terrain rays still start at the camera. Sample counts and quality defaults are unchanged.

With time, water position and ray direction held fixed, moving the camera 64 blocks in X and −32 in Z changed the old calculation's mean absolute bank depth by 0.36604. Mean absolute luminance differences for rain, cloud deck and full sky were 0.17558, 0.15204 and 0.01526. Using the water hit gave zero on all four [GPU probes](../out/air21.log). These probes isolate the sampled environment before Fresnel and the path back to the eye.

The [fixed 1440p storm](../out/bench21.log) and its [repeat](../out/bench21repeat.log) gave identical bank depth to Preview 18 with origins held equal in nine views and the edge checks. In the full storm the water origin changed. Both comparisons measured a maximum display channel difference of 6/255 and a mean absolute difference of 0.053/255 across all pixels. Water pass timings swung from +8.4% to −11.3%. [GPU samples](../out/gpu21repeat.csv) already showed 81–86% utilization before the repeat started. Leave the speed comparison open for an idle machine.

## Verification and next checks

- Seven pack checks and [116 regression tests](../out/full21.log) passed, including the installed Voxy interface check. The [Iris and driver matrix](../out/matrix21.log) passed 41 configurations with 2,141 program instances and 814 unique links. [Distant Horizons](../out/matrix21-basic.log) linked 51 programs. Live distant water and terrain still need a matched client run.
- The focused lighting, optics, ice, reflection, transport, sky, shadow, lamp, contact and air checks passed. [Five studies](../out/study21.log) and the [cascade benchmark](../out/cascade21.log) completed. The flight viewer rejected four test cases with a frozen target or response on one leg. The chart labels and cursor matched all ten stops.
- A clean export of the staged source reproduced the tested ZIP byte for byte. Only the Native archive in MintRay-Lab was replaced. The [backup](../out/previous/2026-12-27_00-02-16_0ebfade998d5.zip) matches Preview 18. The Iris selection and saved options kept their original hashes.
- Next, fly above and below the mountain belt in one pass. Check the sheltered waterline against open swell at the ice edge, then dive. Repeat the timing controls on an idle GPU. The moving-door lighting test remains open.

# Halcyon Native Preview 18

[Rebuild the pack](../README.md) · [Compare the builds](../out/Inlet.html) · [Biome Atmosphere off and on](../out/AirControl.html) · [Reproduce the test](PLAYTEST.md#atmosphere-performance)

The links into `out/` point to local artifacts. The [207-file archive](../out/previous/preview18.zip) has SHA-256 `0ebfade998d52cdd5156a91b163ab5824570dbd4dd352848c31568d295b672c4`. A clean export of the Git index rebuilt the same bytes.

## What changed at the inlet

Fog evaluation ends once a ray has cleared both layers, allowing for the full wind displacement. Water skips sky shading where a reflection is completely covered. A partial hit still blends in the sky at the edge of the screen. Clouds, waves and mist now share four coordinate calculations per noise cell. High, the 16×16 water grid, rounded cubes and the existing sample budgets are unchanged.

An early version gave a small negative optical depth above the alpine belt. Subtracting the clipped polynomial terms before scaling fixes that case. New tests cover nearly level rays at the layer edge, entry and exit from above and below, and interpolation across signed grid coordinates.

In the [cold coast comparison](../out/AirControl.html), the distant ridge gains a cool veil while the near stone stays legible. Enabling the feature in runs 90–91 changed the far patch from 91/108/137 to 123/139/159 and the near patch from 81/74/77 to 80/74/77. These are rounded display RGB means using the Preview 17 patches below. Cloud and wave phase also change between launches.

## What the GPU measured

[The first isolated run](../out/bench18.log) used 24 warm-ups and 96 measured draws per version on an RTX 3070 at 2560 × 1440. Each cell gives milliseconds for Preview 17 → 18 with the same rays. The table measures just the contribution of the two fog layers.

| Ray | Cold coast in rain, Y 65 | Pine, Y 110 | Peaks, Y 128 |
| --- | ---: | ---: | ---: |
| Terrain | 0.2683 → 0.2273 | 0.2509 → 0.2140 | 0.2509 → 0.2161 |
| Sky | 0.3451 → 0.3000 | 0.3451 → 0.2509 | 0.3451 → 0.2816 |
| Reflection | 0.3615 → 0.3113 | 0.3615 → 0.2662 | 0.3615 → 0.2980 |

Maximum absolute optical depth difference was 0.0000298 across all nine views and the additional edge probes. In the fixed offscreen storm, 4 of 11,059,200 RGB channel values changed by one 8-bit level. [The repeat](../out/bench18-repeat.log) reproduced those differences. Across both runs the isolated fog calculation took 13–27% less GPU time in all nine views. The direction of the full resolve and water timing changes varied between runs.

## Rain at dusk in Minecraft

[The shoreline fixture](PLAYTEST.md#climate-comparison) uses a stationary camera in a disposable world, eight chunks, fixed exposure, film off and 96 timed 1440p draws after 24 warm-ups. Every run used the same camera script. The game captures are 1600 × 900. Animation phases vary. The on/off switch also controls the local water response.

| Run | Preview | Biome Atmosphere | Median | p95 | p99 |
| ---: | ---: | --- | ---: | ---: | ---: |
| [85](../out/play-85/results.json) | 17 | Off | 10.211 ms | 14.779 ms | 16.823 ms |
| [86](../out/play-86/results.json) | 17 | On | 12.392 ms | 15.764 ms | 17.300 ms |
| [87](../out/play-87/results.json) | 18 | On | 11.999 ms | 16.285 ms | 16.758 ms |
| [88](../out/play-88/results.json) | 18 | On | 10.806 ms | 16.248 ms | 19.219 ms |
| [89](../out/play-89/results.json) | 17 | On | 9.736 ms | 12.144 ms | 13.018 ms |
| [90](../out/play-90/results.json) | 18 | Off | 6.690 ms | 9.272 ms | 10.563 ms |
| [91](../out/play-91/results.json) | 18 | On | 7.218 ms | 9.224 ms | 9.959 ms |
| [92](../out/play-92/results.json) | 17 | On | 9.980 ms | 13.867 ms | 14.949 ms |

In runs 86–89 the two medians averaged 11.064 ms for Preview 17 and 11.403 ms for Preview 18 (+3.1%). Mean p95 rose 16.6%. Preview 18 was faster in the first pair and slower in the second. Launches varied substantially, including a drop from 12.392 to 9.736 ms between identical Preview 17 runs. Adding runs 91–92 changes the average of the three medians to 10.703 ms for Preview 17 and 10.008 ms for Preview 18 (−6.5%), with nearly identical mean p95. [One-second GPU samples](../out/gpu18-trials.csv) reached 100% utilization at 1,905 MHz during both final draws. They cannot resolve individual frames or separate background work.

In the consecutive Preview 18 control runs 90–91, turning on Biome Atmosphere added 0.528 ms (+7.9%) at the median and reduced p95 by 0.048 ms (−0.5%). One pair met the provisional 8% median and 10% p95 limits. Repeated confirmation is still open. These timings do not establish an FPS improvement.

## Verification and next checks

- Seven pack checks and [113 regression tests](../out/full20.log) passed, including the installed Voxy interface check. The [Iris and driver matrix](../out/matrix20.log) passed 41 configurations covering 2,141 program instances and 814 unique links. The [Distant Horizons check](../out/matrix20-basic.log) linked 51 programs. Live far terrain remains unverified.
- The focused lighting, optics, ice, reflection, transport, sky, shadow, lamp, contact and air checks passed. [Five studies](../out/study20.log) and the [cascade benchmark](../out/cascade20.log) completed separately. The [build comparison](../out/Inlet.html) and the [Preview 17](../out/AirControl17.html) and [Preview 18](../out/AirControl.html) option comparisons contain 54 PNGs checked byte for byte against the source frames.
- Only the Native ZIP in MintRay-Lab was replaced. The [backup](../out/previous/2026-12-26_23-31-00_0704afc9f40f.zip) matches Preview 17. Iris selection and saved pack options retained their original hashes.
- Repeat under stable GPU load with alternating settings before increasing the sample budget. Check a natural pine-to-mountain boundary in motion, then the covered shore and a waterline crossing. The moving-door lighting test remains separate.

# Halcyon Native Preview 17

Links into `out/` refer to local test artifacts. To generate a shader ZIP from this branch, run `python -B build.py` in the repository root. See [the playtest guide](PLAYTEST.md) to reproduce the comparisons.

[Installed archive](../out/previous/preview17.zip) · [Shoreline comparison](../out/Climate.html) · [Altitude comparison](../out/Altitude.html) · [Test route](PLAYTEST.md#climate-comparison) · [Environment plan](ENVIRONMENTS.md)

**Archive SHA-256** `0704afc9f40f12302b707b39f17521fb227b67710116a60df4a9312342bc0e7d`

## Air and water by biome

**Sun, Moon and Planets → Biome Atmosphere** starts on. Iris maps 46 named Overworld biomes to six responses. Cold coasts gather low mist. Reef air is clearer. Dust warms the light between ridges. Wetland fog stays low. Pine forests and mountains have separate upper cloud heights. Other IDs keep neutral air. The camera biome drives the whole view with a gradual transition. A distant mountain does not supply its own climate. The water instead uses the local surface tint to control absorption and short ripples. Unusual resource pack tints may give a different result. Switching the option off restores the previous treatment. High, 16×16 water and rounded cubes remain the defaults.

The [nine pairs](../out/Climate.html) compare Preview 16 and 17 with the same shore, exposure, driver, eight chunks and film off in Minecraft 1.21.11. The camera faces three stone ridges from water level. Look for separation in the cold inlet, a clearer warm shelf and a dusty far wall. In [the early build](../out/play-79/frames/swamp.png) the swamp still looked turquoise. After changing sediment absorption, [the shallow bed](../out/play-80/frames/swamp.png) shifted toward olive. The moving swells remain visible even in this narrow fixture. Review sheltered displacement separately.

At 1600 × 900, the mean displayed RGB of a distant wall patch (x 706–824, y 300–339) changed from 92/109/137 to 123/139/159 in the cold inlet and from 95/111/139 to 167/155/147 in the desert. The near wall (x 1260–1429, y 486–526) moved by at most two rounded levels per channel across the seven forward views. The two downward views instead look at water. These are display samples, subject to cloud and water phase.

**Biome Weights (19).** In [run 78](../out/play-78/results.json), four ticks after changing the client biome from warm to cold ocean, the raw cold value was 255/255. The lower row still showed 208 warm and 46 cold. After settling it showed 3 warm and 252 cold. This trial used the earlier build before the water and near fade adjustment. The properties, chart function and display program match the installed build. The driver changed the biome under a stationary spectator in a disposable world.

**Air Extinction (20).** [Run 83](../out/play-83/results.json) measured the fraction of light lost in air and [run 84](../out/play-84/results.json) recorded the corresponding normal views. The [viewer](../out/Altitude.html) shows all channels. The table uses the green channel over 32 × 16 centre pixels on the same wall 80 blocks away. Rain curtains and final distance fade are excluded.

| Camera height | Plains | Old growth pine taiga | Jagged peaks |
| ---: | ---: | ---: | ---: |
| 68 | 20.7% | 42.8% | 37.7% |
| 95 | 12.2% | 15.5% | 24.7% |
| 110 | 10.2% | 32.3% | 39.0% |
| 128 | 8.9% | 9.0% | 65.8% |
| 180 | 5.9% | 5.9% | 5.9% |

## Rainy inlet cost

| Run in launch order | Build | Median | p95 | p99 |
| --- | --- | ---: | ---: | ---: |
| [77](../out/play-77/results.json) | Preview 16 | 6.641 ms | 9.454 ms | 10.238 ms |
| [80](../out/play-80/results.json) | Preview 17 | 7.219 ms | 9.318 ms | 10.646 ms |
| [81](../out/play-81/results.json) | Preview 17 | 7.328 ms | 8.936 ms | 9.359 ms |
| [82](../out/play-82/results.json) | Preview 16 | 6.460 ms | 8.193 ms | 9.801 ms |

Each run measured 96 stationary GPU draws after 24 warm-ups at 2560 × 1440 on the RTX 3070. The mean of the two medians rose from 6.55 to 7.27 ms (+11.0%). This misses the proposed 8% target. Mean p95 rose 3.4%, within the 10% target. These measurements cover the entire build change in one scene and exclude normal game tick and presentation cost. Recheck the same scene with the option switched off and isolate reflected sky work before increasing sampling.

## Verification and next checks

- The 207-file archive matches runs 80, 81, 83 and 84. The two viewers contain 48 lossless PNGs verified byte for byte. The [installer backup](../out/previous/2026-12-26_12-20-01_18eac28faf93.zip) matches Preview 16. Only the Native archive in MintRay-Lab was replaced. Both the Iris selection and saved pack settings retained their pre-install hashes.
- Seven pack checks and [111 regression tests](../out/full19.log) passed, including the optional installed Voxy interface check. The [Iris and RTX 3070 matrix](../out/matrix19.log) covered 41 configurations, 2,141 program instances and 814 unique links. The [Distant Horizons branch](../out/matrix19-basic.log) linked 51 programs. The [five studies](../out/study19.log) and [cascade benchmark](../out/cascade19.log) ran separately. No live distant terrain compatibility claim follows from those checks.
- The two routes cover all six families plus neutral plains in constructed Overworld scenes. They do not cover all individual biomes, continuous movement, modded dimensions, natural terrain transitions or a portal. Next compare a slow flight through the pine belt with a natural boundary crossing. Include a roof, a cave exit and a waterline change. Keep the separate moving-door lighting test open. Nether and End art passes remain on the [roadmap](ROADMAP.md).

# Halcyon Native Preview 16

[Installed archive](../out/previous/preview16.zip) · [Ocean comparison](../out/Ocean.html) · [Motion preview](../out/play-76/Ocean.mp4) · [Test route](PLAYTEST.md#ocean-comparison) · [Roadmap](ROADMAP.md)

**Archive SHA-256** `18eac28faf930c8315224dc29a405e1b6908a9e709c67fffc5a72160f05f9e49`

## Ocean swells and white water

Water Surface Displacement now starts at Natural. Look along a crest, then down from above. Four oblique wave groups lift and shift the surface. Micro Ripples adds shorter wind waves, Sea Foam reveals narrow films of white over aerated green water, and Windblown Spray lifts a veil above nearby crests when looking toward the horizon. The High preset, the 16×16 grid, and the user's choice of wind and clarity are independent. The Smooth option in Surface Pixel Grid gives the closest view of fine detail.

The [comparison](../out/Ocean.html) contains 12 pairs of lossless 1600 × 900 frames taken on Minecraft 1.21.11, with the same camera driver, manual exposure and film off. Shots include a low-angle silhouette, a top view, rain frames 15 ticks apart, stone outcrops, shallow gravel, and two views from below. The camera and lighting settings are matched. Wave, rain and cloud phases can differ. The older ocean was almost flat at eye level. Individual ridges now rise against the sky. At the outcrops, foam hugs the wet side of the rock. In the elevated pond the bed remains visible. The final build reduces pond foam and makes close foam less uniform than the first two trials.

| Run | Open water, 8 chunks | Median | p95 | Maximum |
| --- | --- | ---: | ---: | ---: |
| [67](../out/play-67/results.json) | Preview 15, High, 16×16 | 6.435 ms | 7.754 ms | 8.147 ms |
| [73](../out/play-73/results.json) | Preview 16, High, 16×16 | 7.542 ms | 8.103 ms | 8.387 ms |
| [74](../out/play-74/results.json) | Preview 16, strong wind, Smooth | 8.396 ms | 8.965 ms | 9.219 ms |

Each timing covers 96 stationary GPU draws at 2560 × 1440 after 24 warm-ups on the RTX 3070. Preview 16 costs an additional 1.107 ms at the median in the matched test. Run 74 also increases reflection, wave and cloud sampling. These are local draw timings. They do not predict game frame rates on other hardware.

The [motion preview](../out/play-76/Ocean.mp4) uses run 74’s smooth settings and the same verified archive. [Run 76](../out/play-76/results.json) reads the game framebuffer on each tick. It includes four shots of 60 frames each. Encoding uses the recorded intervals within each shot. All 240 frames decoded at 1600 × 900, with strictly increasing presentation times and a total duration of 11.92 seconds. The camera driver gained this optional recording mode after the paired tests. The first recording in run 75 stalled on synchronous screenshots and is unsuitable for judging speed.

## Verification and limits

- Iris preprocessing, syntax checks and RTX 3070 driver linking passed [37 configurations](../out/matrix18.log), with 1,942 active program instances and 751 unique links. The [Distant Horizons configuration](../out/matrix18-basic.log) linked 51 programs. This verifies compilation. The open ocean captures used the normal terrain renderer. The [separate cascades benchmark](../out/cascade18.log) also ran.
- Installed the checked ZIP as Halcyon-Native.zip in MintRay-Lab. The existing pack selection and saved shader options matched their pre-install hashes. The installer retained a [Preview 15 backup](../out/previous/2026-12-26_02-07-03_fe6247636566.zip).

- The archive contains 206 files. Its SHA-256 matches the packages in runs 73 and 74. All 24 embedded PNGs in the comparison passed the image check. The seven pack tests, 104 additional tests and five offscreen studies passed.
- On the GPU, 4,096 sampled Natural positions reached −0.69 to +0.93 blocks in clear weather and −0.92 to +1.24 blocks in rain. The extreme test measured up to 1.51 blocks of lift and 0.23 blocks of lateral movement. Neither diagonal of any of the sampled quads flipped when corners were pinned. These are synthetic measurements.
- The controlled surface test averaged 9.43% foam cover at fixed inputs in clear weather and 18.96% in rain. The synthetic strong crest averaged 58.79%. These are material mask measurements. Ocean-wide cover varies. A separate fixture tests whether a foreground blocker suppresses the screen-space spray.
- The near mesh needs Iris custom images and reversed culling. The Off path keeps surface shading without geometric displacement. Wave height follows local surface availability and a broad sea-level estimate. Dry, unknown, covered and stacked corners stay pinned. This is a moving height field with limited lateral motion. It cannot roll over into a hollow barrel. The eye medium, boat physics and entity collisions still use the game water level. The visible spray has no independent particles beyond the screen edge.
- Next test a boat passing a breakwater and an exposed river at sea level. Capture a slow pan across the mesh boundary and two waterline crossings before expanding the displacement radius.

# Halcyon Native Preview 15

[Installed archive](../out/previous/preview15.zip) · [Cave comparison](../out/Cave.html) · [Roadmap](ROADMAP.md) · [Transport](TRANSPORT.md)

**Archive SHA-256** `fe6247636566cb8f9f105a414ffdf19222fd881c97b36c9521b1dea27e2d346f`

## Indirect lighting on stone

Choose **Lighting → Screen-Space Diffuse Rays → Reservoir Lab** in the Overworld. High still uses Spiral. The five preset tiers, 16×16 grid and rounded celestial bodies retain their defaults. This preview changes opt-in lighting and camera diagnostics.

The old replay algorithm retraced up to three candidates and displayed the randomly chosen winner after weighting. The new version displays the weighted average over the selection step. It retains the winner for future replay. The filter works on incident light in three half-resolution passes, guided by surface geometry and variance. Full-resolution receivers apply their own reflectance. Black channels stay black. There is no division by pigment. The extra workspace costs about 14.1 MiB at 1440p if both sides of the target are allocated. See the [transport notes](TRANSPORT.md).

[Four matched views](../out/Cave.html) compare Preview 14 and Preview 15 at fixed exposure. Five wall and ceiling regions in four 1600 × 900 screenshots give the following display-space statistics. Each row uses a fresh isolated client with the same camera driver. Means, percentile spans and RMS values use a 0–255 scale. The outlier rule is a brightness excess above both 18 levels and four local median absolute deviations. Texture, smoke and animated light can count as outliers. RMS measures temporal variation across the four samples. These are local indicators of stability.

| Run | Version and method | Mean | P90−P10 | Outliers | Temporal RMS | GPU median / p95 / maximum in ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| [58](../out/play-58/results.json) | 14 reservoir | 62.09 | 93.35 | 1.2603% | 4.33 | 9.483 / 9.812 / 9.845 |
| [59](../out/play-59/results.json) | 14 spiral | 54.84 | 99.19 | 0.1063% | 1.15 | 3.304 / 4.593 / 5.521 |
| [60](../out/play-60/results.json) | 14 four bounces | 62.94 | 90.29 | 0.1292% | 1.66 | 5.398 / 5.811 / 5.859 |
| [63](../out/play-63/results.json) | 15 reservoir | 62.65 | 90.57 | 0.1333% | 1.33 | 10.123 / 11.354 / 147.939 |
| [65](../out/play-65/results.json) | 15 reservoir repeat | 63.20 | 89.71 | 0.1746% | 3.36 | 10.534 / 14.927 / 16.274 |
| [66](../out/play-66/results.json) | 14 reservoir repeat | 62.38 | 93.49 | 1.3497% | 4.47 | 9.484 / 10.948 / 11.492 |

On the dark left wall the outlier rate fell from 1.786% to 0% and temporal RMS fell from 5.78 to 0.85. The mean there rose from 29.79 to 30.81. Across the five regions the change in mean was under 1% and the P90−P10 span fell by about 3%. Four bounces remains a useful cheaper control. Its history behaves differently after a light is removed.

The client timed 96 separate stationary draws at 2560 × 1440, eight chunks, RTX 3070 after 24 warm-ups. The reported p99 is the largest draw of those 96. One draw in run 63 took 147.939 ms. The timing data alone cannot identify the cause. The maximum in run 65 was 16.274 ms. Across these two pairs, median cost rose by 0.64–1.05 ms. The aggregate outlier fraction fell 87–89%. The repeat had moving particles against the [right wall](../out/play-65/frames/cave.png) and temporal RMS rose there. On the less obstructed left wall it fell from 5.97 to 0.92 on the repeat. Do not generalize this result to unrelated scenes. The [study procedure](PLAYTEST.md) keeps the target size fixed while collecting the images. Runs 61 and 62 used an earlier candidate that divided by a bounded estimate of reflectance. They are excluded from the final results.

## Camera diagnostics

**Diagnostics → View → Screen Motion** shows motion even during a long exposure. **History Weight** shows the previous-frame fraction used by the camera. A fresh sample starts at zero. A completed shutter holds at one. These views receive the complete opaque lighting input. Both controls remain independent of the GI history views.

## Full route

[Run 64](../out/play-64/results.json) produced 35 stills in three dimensions plus seven motion captures. The [interactive route](../out/play-64/Route.html) plots 1,200 GPU draw samples under the 14 overrides from run 57. The corrected final camera sees the [rounded cube black hole](../out/play-64/frames/lens.png). The preceding pose captures the [giant and rings](../out/play-64/frames/end.png). The script changed since Preview 14. Use the dedicated cave runs above for the matched comparisons.

| Test | Median | p95 | p99 |
| --- | ---: | ---: | ---: |
| Coast | 7.563 ms | 9.017 ms | 9.270 ms |
| Pool | 13.152 ms | 14.238 ms | 14.659 ms |
| Cave | 15.039 ms | 16.159 ms | 18.100 ms |
| [Moving route](../out/play-64/motion/timing.json) | 12.987 ms | 15.627 ms | 16.848 ms |

The maximum moving draw was 20.992 ms at tick 510 near the waterline. Timing covers GPU draws only. The isolated offline client reported Realms authentication, an anisotropic filtering option warning and server lag. It finished the prescribed route. Shader reloads, 16 chunks, multiple GPU families, Voxy and Distant Horizons terrain coverage remain open.

## Validation

The [seven archive checks](../out/pack17.log), [96 renderer checks](../out/checks17.log) and [five offscreen studies](../out/study17.log) passed. A moving slab fixture compared newly covered and exposed regions with a reset trace using identical random seeds. Both produced identical raw light on the first changed frame. The stable portion retained its 16-frame history. A second fixture placed every half-resolution receiver on a black stripe and still retrieved incoming light for neighboring bright texels. These are synthetic tests. The in-game motion route changes location and weather but never performs this exact slab experiment.

The [35-case matrix](../out/matrix17.log) used the pinned Iris parser on all five presets, diagnostics, disabled paths and combined options. It covered 1,844 program instances. The NVIDIA driver linked 746 distinct sources after deduplicating byte-identical stage groups. The [DH symbol and fallback check](../out/matrix17-basic.log) linked another 51 programs with representative material IDs. Those results do not validate distant geometry in a live client.

The installer backed up Preview 14 and verified the side-by-side ZIP in MintRay-Lab against the exact archive used by runs 63, 64 and 65. Iris selection and saved pack options were unchanged. The ZIP contains 204 files. Diagnostic scripts, generated images, game data and temporary compiler output remain outside the archive.

**Next experiment.** Build a moving door in the cave and extinguish its lamp while lava stays visible. Use fixed exposure, a constant frame size and paired paths with and without replay. Time the trace and reconstruction separately. Preserve the fast removal of indirect light before attempting to lower the ray budget.

# Halcyon Native Preview 14

[Archived build](../out/previous/preview14.zip) · [Roadmap](ROADMAP.md) · [Light transport](TRANSPORT.md) · [Cave benchmark](CASCADES.md) · [Voxy](VOXY.md)

**Archive SHA-256** `e5f75ee9a1c4e2637b2a9f34f1f0ad60f81fd09f6eeae4a06856c216de1414c6`

**Defaults.** High, 16×16 surface sampling and rounded cubes remain selected. The new default visuals are moving lava convection, a separate magma response, wind-driven rain curtains, eight lunar phases, smaller celestial disks, colored atmospheric scattering and an End black hole. For the giant try yaw 104°, pitch −27°. For the lens try yaw −61.5°, pitch −31°. The sky uses original procedural shading. The lens is artistic.

**Opt-in work.** Water dispersion, disturbed night plankton, voxel emitter reflections, expanded LabPBR, half-resolution diffuse paths, reservoir replay, temporal smoothing and tripod exposures. Use the [camera route](PLAYTEST.md) for exact options. Modes 2 and 3 reject geometry changes but can retain a fading contribution after an illumination-only change. The local reflection approximation uses voxel classifications and propagated light. It does not capture general offscreen color. Temporal smoothing reprojects natural camera movement and uses a neighborhood clamp. It has no subpixel projection jitter.

## Build and evidence

[All 89 renderer checks](../out/checks15.log) passed on the final sources. [Run 57](../out/play-57/results.json) completed with the same archive and driver hash as run 56. After both runs the scene driver was corrected to target the End explicitly for the last teleport. The corrected camera still needs a live retest. No runtime files changed.

The MintRay-Lab side-by-side archive matched this hash during Preview 14 testing. The installer preserved the previous ZIP and both settings files. [Run 56](../out/play-56/results.json) reached all three dimensions and produced 35 files. Use 34 for review. The final lens camera returned to the Overworld after the valid [End view](../out/play-56/frames/end.png). Treat [these black hole images](../out/test-lens-1.png) as offscreen evidence. The next run must explicitly teleport within the End.

The measurements below compare High against the same archive with 14 experimental overrides. The client measured 96 GPU draws per scene at 2560×1440, eight chunks, RTX 3070. This is one run per condition. Neither total frame time nor individual option costs can be inferred.

| Scene | High median / p95, ms | Combined median / p95, ms |
| --- | --- | --- |
| Gravel coast | 4.243 / 4.907 | 7.351 / 7.809 |
| Pool | 5.560 / 6.015 | 12.450 / 13.110 |
| Lava cave | 3.906 / 4.596 | 13.761 / 14.287 |

The [combined motion route](../out/play-57/motion/timing.json) sampled 1,200 ticks. Median GPU draw time was 12.193 ms, p95 was 13.671 ms, p99 was 14.107 ms and the slowest draw was 14.665 ms. This trial used all 14 overrides. The default route contains the three stationary measurements only. Do not treat Preview 13 as a matched cost control. Keep the 16-chunk release benchmark open.

The [interactive viewer](../out/Features.html) compares 13 camera positions. Each pair uses the same ZIP and camera driver. The late shots may differ in animation phase. Compare the crest at night, the lamp and pier, the light under the ice and the lava pool. The viewer deliberately excludes the invalid lens pose.

**Next change.** The [combined cave](../out/play-57/frames/cave.png) has bright speckles on the wall compared with [High](../out/play-56/frames/cave.png). Repeat at fixed exposure, first changing only reservoir reuse, then adding voxels and reflections individually. Compare firefly rate and energy against independent paths. Leave these modes opt-in. [Night plankton](../out/play-57/frames/nightSurf.png) stays at the foot of the falls. Test a lower radiance there against the dark [unlit pool](../out/play-56/frames/nightSurf.png).

**Diagnostic caveats.** Turn Long Exposure off before checking views 17 and 18. The shutter takes priority. Those views skip part of the normal lighting resolve, so temporal weight is indicative only. The GI tooltip describes a nonzero indirect sample count as required. That control affects the spiral and ambient occlusion. The experimental paths run independently. Two [depth overlap tests](../out/horizon15.log) and three [temporal tests](../out/temporal15.log) passed on the final shader sources.

- Six [pack tests](../out/pack15.log) passed. The [32-case matrix](../out/matrix15.log) preprocessed settings with the pinned Iris parser and linked 1,651 native programs on the RTX 3070. The [fallback case](../out/matrix15-basic.log) linked 51 with DH symbols and representative material IDs. The mod injects real material IDs at runtime. Voxy is a separate callback interface.
- Earlier trial [54](../out/play-54/results.json) completed the metal room, grazing angle and wet stone with reservoir paths, adaptive metering, temporal smoothing, displacement, voxel flow and lamps. [55](../out/play-55/results.json) completed those three cameras with a one-second shutter and Distant Horizons 3.4.1. The DH log reported two unexpected combined opaque/translucent passes during initialization. The test map did not establish the LOD transition. Keep vanilla terrain as the reference. Follow [Iris DH integration](https://shaders.properties/current/reference/mod-support/distant_horizons/) for the projection and depth conventions.
- The [indirect light measurements](TRANSPORT.md) and [cascade study](CASCADES.md) are synthetic GPU fixtures. Use the [interactive error maps](../out/cascades/index.html) to check the thin wall, corner and sealed chamber. At matched time the 2D HRC variant used 1,294 KiB and scored 0.008933 direct RMSE. A 32-ray grid traversal used 16 KiB and scored 0.007840. HRC remains a laboratory option.
- Full gameplay coverage of Voxy, authored resource packs, temporal camera cuts, other GPU vendors, 16-chunk performance and extended stability remain open. Follow the [roadmap](ROADMAP.md) before extending or publishing.

# Halcyon Native Preview 13

[Water comparison](../out/Water.html) · [Current survey](../out/Currents.html) · [Archive](../out/previous/preview13.zip) · [Rollback](../out/previous/preview12.zip)

**Archive SHA-256** `804b2cf24c2d80fc9df2b446ddab5bec4b92621b21cb4bcdedc5a1562172eece`

The optional Overworld current pass relaxes local slopes across a 64 × 32 × 64 surface field. It rejects solid and unknown neighbors, limits tracing through corners, and detects falling sheets and bubble sources. Surface displacement uses bounded horizontal and vertical motion pinned at dry edges. Wave groups, impact foam, rain crowns and splash glints respond to the selected world grid. The shader estimates visible motion, leaving gameplay physics to the game.

- [Survey 49](../out/play-49/results.json) verified four headings, imposed slopes, a closed dam and two isolated bubble sources before the final falloff change. The current fixture measured speed increasing from 0.6660 to 0.7734 beside the post with lateral flow around it. The blocked test rows stayed at zero. Mesh tests covered 8,192 samples.
- The [driver matrix](../out/matrix14-release.log) linked 1,116 programs across 22 cases. [Fallback](../out/matrix14-basic.log) linked 49. Run 51 timed out on startup. Independent retry [52](../out/play-52/results.json) returned 15 water frames. [Run 53](../out/play-53/results.json) returned 33 scenes and a full [motion trial](../out/play-53/motion/timing.json) with Voxel and Natural displacement.
- At 2560 × 1440 and eight chunks the 1,200-tick route measured 6.291 ms median, 7.017 ms p95, 7.888 ms p99 and 9.675 ms maximum GPU draw time. This is a single trial. The installed copy matched the hash above and preserved both Iris selection and Native settings. Remaining checks include real shorelines, stacked falls and negative-coordinate walks at all grid extremes.

# Halcyon Native Preview 12

[Compare nine lighting scenes](../out/Lighting.html) · [Build archive](../out/Halcyon-Native.zip) · [Previous archive](../out/previous/preview11.zip) · [Active roadmap](ROADMAP.md)

**W1 handoff at Preview 12.** Use the four channel headings, current and dam in [run 44](../out/play-44/results.json) as scene references. Capture occupancy and velocity with the optional current solver enabled before changing foam. Check that a closed dam stops imposed current and that removing a post clears its wake. Keep the low-sun pan and dense lamp timing open under L1.

## What changed

- High and Ultra now use continuous weighted shadow filters with 9 and 16 paired comparisons on supported hardware. The old early exit could cut across a widening shadow. The new filter follows blocker separation and limits the depth correction per sample on inclined receivers. Lower tiers retain the smaller sampling pattern.
- Sky and ground fill respond independently of direct sun visibility. Contact shadows remove direct light without taking out the surrounding fill. The reduced-resolution contact pass rejects coplanar samples and resolves across matching surfaces.
- **Lighting → Local Block Light** checks the mapped emitter and tests paths to different parts of its surface. **Screen-Space Contact Shadows** and **Local Block Light** remain opt-in. **Diagnostics** gains eight views for visibility, direct light, sky and ground, block lighting, ambient occlusion, diffuse bounce, contact shadows and the two lightmap levels.

## Matched images

[Preview 11 control](../out/play-41/results.json) and [Preview 12 candidate](../out/play-43/results.json) used the same scene driver, manual exposure, neutral stock, 16×16 grid, local lamps and half-resolution contacts. Grain and glare were off. Run `python -B tools/shadow_review.py 41 43` for the measurements below. They describe four edges in 1600×900 display images. The step column is the 90th percentile of the largest adjacent brightness change along each scan, normalized to edge contrast. The last column measures RMS deviation from a straight edge.

| Shadow | Contrast, luma levels | 10–90% width, px | Step | Edge deviation, px |
| --- | --- | --- | --- | --- |
| Deck | 81.18 → 77.67 | 9.31 → 8.50 | 14.19% → 12.34% | 0.64 → 0.29 |
| Canopy | 81.32 → 78.25 | 16.57 → 11.45 | 10.15% → 9.43% | 0.82 → 0.34 |
| Low sun, deck | 82.18 → 78.53 | 16.87 → 15.99 | 8.59% → 7.17% | 1.25 → 0.54 |
| Low sun, canopy | 82.46 → 79.53 | 41.36 → 28.48 | 8.37% → 4.55% | 1.89 → 0.94 |

The transitions narrowed and the steps decreased in all four samples. Contrast fell slightly with the restored fill. Some stair-stepping remains in the [low canopy](../out/play-43/frames/penumbraLow.png). A continuous grazing-angle pan still needs its own paired test.

## Verification and limits

- Isolated Minecraft Java 1.21.11 with Iris 1.10.6-vibris.3 on an RTX 3070, NVIDIA 617.42. Run 44 completed 33 captures across all three dimensions. Moving the camera before constructing the fixture fixed the unloaded-position errors from runs 39 and 40. Both [metal](../out/play-44/frames/metalReflection.png) and [wet stone](../out/play-44/frames/wetStone.png) now show the intended geometry.
- [Moving route](../out/play-44/motion/timing.json) at 2560×1440 and 8 chunks recorded 1,200 GPU draw intervals across the rainy pier and dive. Median 5.27 ms, p95 7.08 ms, p99 8.06 ms, maximum 11.72 ms. Stationary median / p95 over 96 draws each was 4.43 / 5.83 ms in the meadow, 5.47 / 6.57 ms at the pool and 3.66 / 4.92 ms in the cave. The pool median rose from 5.18 ms in run 40. Repeat matched trials before attributing the difference. These GPU intervals exclude other frame costs and the motion route lacks a paired control.
- [Driver matrix](../out/matrix13-final.log) passed 860 links across 17 cases. The [fallback](../out/matrix13-fallback.log) passed 49. Six pack tests and 43 renderer tests passed, including [inclined shadow receivers](../out/p12-shadow.log), [six lamp apertures and stale emitters](../out/p12-lamp.log), and [contact at three resolutions](../out/p12-contact.log). Coast and storm studies rendered offscreen.
- Inclined receivers initially self-shadowed. The corrected filter passed the plane and thick-blocker controls through 5:1 slopes. Very thin blockers at grazing angles may still leak. Unknown voxels, one source per bin and the transition back to scalar light limit local lamp accuracy. Dense groups need their own timing run.
- Installed to MintRay-Lab after matching the archive against runs 43 and 44. The active pack selection and saved options were unchanged. SHA-256 `b5758cc23b32dbf615379a64bcd2a6a7a99f0770149d2a0333d8eb1f1053d399`.

---

# Halcyon Native Preview 11

**Next work** — [L1 in the active roadmap](ROADMAP.md#l1--sharper-light-with-smooth-shadow-gradients). Begin with the fence and doorway gradient controls. Keep the [earlier experiment notes](EXPERIMENTS.md) as reference. Compare stationary and moving views separately.

[Preview 10 in game](../out/play-39/frames/end.png) · [Preview 11 in game](../out/play-40/frames/end.png) · [Round offscreen study](../out/orbit-round.png)

The prior blue gas giant and broad gold bands missed the warm, stormy skyline in the supplied End references. The native End resolve in `shaders/lib/void.glsl` now shades a curved cloud deck with a sheared storm eye, layered warm haze, thinner ring gaps, rose and violet dust, and a brighter low horizon. The Overworld, moon, distant sun and comet sit behind the giant. All surfaces are procedural. This is an analytic sky model. The halo and clouds approximate depth without a full volumetric simulation.

In **Sun, Moon and Planets**, Overworld in the End and Comet start on. Gas Giant Lightning starts off. These options are independent of all five profiles. The 16×16 surface grid, High profile and rounded cubes remain the defaults.

## Evidence and limits

- [Control 39](../out/play-39/results.json) and [candidate 40](../out/play-40/results.json) ran the same scene driver on the RTX 3070 in isolated Minecraft Java 1.21.11 with Iris 1.10.6-vibris.3. Each reached all three dimensions and captured 33 frames. The End comparison shows the storm, companion system, comet and warm rings at the same camera pose. The dragon and animation times differ. No End GPU timing or continuous motion comparison was taken.
- Both runs logged five unloaded-position errors setting up the metal fixture after coastal dawn. Exclude the metal and wet-stone shots from this pair. The test driver now moves to the fixture and waits for chunks before filling blocks. The test runner now rejects that log message. The new driver compiled. Repeat the full route to verify the fixture before trusting its images.
- [Iris and WGL matrix](../out/matrix12.log) passed all 458 program links across nine cases, including all five tiers. Six pack checks and the lighting, optics, ice, reflection and transport tests passed. Three new offscreen checks in `tools/sky_checks.py` cover companion and comet isolation, localized lightning and decay, finite color and time wrap at shape and bevel extremes. The lightning test and spherical comparison were offscreen. The earlier test assumed the comet tail stopped at a fixed column. It now checks the opaque planet and distant opposite sky separately.
- Stationary 1440p draw medians at eight chunks moved from 4.521 to 4.504 ms for meadow, 5.431 to 5.180 ms for pool and 4.103 to 3.658 ms for cave. Other GPU tests overlapped the control, the server reported stalls, and these timings cover the Overworld. Draw no performance conclusion about the End from them.
- Installed `Halcyon-Native.zip` in MintRay-Lab. Verified SHA-256 `a57e22364235e2e11bd9b601cb4fe5d7bcf179adb55d98b4340ebf288b7ada8c`. Only the packaged README differs from run 40. All game shader files matched byte for byte. The Iris settings and shader options were unchanged. The [prior ZIP](../out/previous/preview10.zip) remains available for rollback.

---

# Halcyon Native Preview 10

- **Materials → Opaque Material Reflections** replaces the approximate ambient specular term on Overworld LabPBR terrain and native metals. The resolve reads world-space normals, material roughness and RGB Fresnel reflectance. It uses the existing depth-checked screen-space reflection trace and analytic sky fallback. The [matched metal fixture](../out/opaque-reflections-comparison.png) shows the emission and red test wall reflected in metal.
- **Lighting → Screen-Space Diffuse Rays** traces three or four bounded cosine rays against opaque depth. It replaces the previous diffuse bounce approximation while retaining screen-space occlusion. A synthetic GPU test confirms that valid rays transfer color from a wall and reject sky, offscreen and coplanar hits. It covers a single local bounce and has no persistent GI history.
- **Photography → Exposure Metering → Adaptive** stores one pixel of exposure history. Brightening and darkening use separate rates. Camera jumps, large turns and medium changes reset the meter. The standalone GPU test verified convergence across 30, 60 and 144 FPS inputs and invalid-history recovery. The one-pixel composite uses [Iris buffer sizing](https://shaders.properties/current/reference/shadersproperties/rendering/) and [non-cleared history](https://shaders.properties/current/reference/constants/buffer_clear/).
- Wet stone gains patchy puddles. Four depth probes estimate nearby depressions and drainage, then select a coherent surface film and matching ripple strength. Synthetic depth tests passed for flat ground, a raised rim, drainage and an unrelated distant edge.

Diffuse rays, opaque reflections and the adaptive meter are opt-in. The package continues to use original Native shader code. HRC, long-range or multi-bounce path tracing, SVGF, ReSTIR GI, and both LOD integrations remain open. The exposure history is a separate scalar signal from GI history.

The final archive passed six pack checks and linked 210 raster or compute programs across four configurations. [Focused Iris run 38](../out/play-38/results.json) completed with diffuse rays, adaptive exposure, LabPBR, contact shadows, flood GI, voxel water and opaque reflections enabled. The [wet-stone capture](../out/preview10-wet-stone.png) shows a puddle reflecting the bright panel. This run exercises the Overworld and confirms combined rendering. It does not independently measure exposure convergence during a live camera move.

The exact archive from run 38 was installed in MintRay-Lab. Iris still selects Halcyon-Native.zip.

[Final ZIP](../out/Halcyon-Native.zip) · [Roadmap](ROADMAP.md)

---

# Opaque reflection preview

**Materials → Opaque Material Reflections** enables an experimental Overworld terrain pass. Native metals and decoded LabPBR materials use captured world-space normals, material roughness and RGB Fresnel response. A depth-checked screen-space ray samples the opaque scene. Analytic sky and ground illumination cover misses. Rough materials favor that fallback. The pass reads the original opaque buffer and writes into the normal deferred resolve, keeping it available to water and ice without feedback.

The feature defaults to Off. It adds two full-resolution material buffers and shares the existing reflection ray budget. Offscreen objects still require environment captures or another world-space source. This pass does not add path tracing, temporal accumulation, or mod compatibility.

[Build archive](../out/Halcyon-Native.zip) and [workflow](PLAYTEST.md). The GLSL matrix linked 204 programs across four configurations, including the combined PBR, flood lighting and contact-shadow path. The focused in-game comparison uses runs 35 and 36.

---

# Halcyon Native Preview 09

- **Aerial Depth** adds a low aerosol layer and wavelength-dependent atmospheric extinction over the existing haze. The sun can light the layer at dawn without filling enclosed caves with daylight. The model uses approximate sea-level and molecular scale heights.
- **Procedural Terrain Relief** adds world-anchored pore and grain normals to common rock and sediment. The details fade with projected footprint. Authored LabPBR material parameters take precedence.
- **Water Surface Displacement** is an experimental vertex pass for open water. Four mapped wet cells must agree before a corner moves. Unmapped water, shorelines, accessible corners near the volume edge, and low flow surfaces retain their original geometry. The optical rays use the displaced position and its long-wave slope. River current estimation uses the original surface slopes. The volume covers the near field and requires the Iris custom image path. Underwater camera classification still comes from the game.
- **Photographic Aperture** and **Focus Distance** add a depth-aware disc gather in linear HDR for stills and video. The focal plane stays sharp and foreground samples suppress far-edge bleed. The circle of confusion is capped at 23 pixels. Very thin silhouettes and layered translucent surfaces remain approximate.

Aerial depth and terrain relief are on by default. Displacement and aperture start off because of the scope and cost of those paths. The existing 16×16 water grid remains selected.

Six build checks and 19 optics tests passed, including the wet-corner guard, a finite-difference check of mesh slope, the height-column integral, and the focal plane. Lighting, ice and reflection tests also ran. The isolated route compares **Water Edge**, **Waterline**, and **Coastal Dawn** at identical camera settings, with matching earlier fixtures for waterfalls, pond reflections and the End. The lens scene uses a five-block focus distance and an aperture strength of 1.

The [Preview 08 control](../out/play-30/results.json) and [Preview 09 run](../out/play-33/results.json) completed across all three dimensions, with 30 named views each. The [matched water, dawn, and waterfall comparison](../out/preview09-in-game.png) shows the near focus plane and softened background with the optional lens enabled. It also shows how much the base terrain and atlas still shape the final image. The guard and wave slope were verified independently on the GPU. The live comparison enables multiple features and cannot isolate the contribution of each.

The final Iris and OpenGL matrix linked 1,488 programs across 30 configurations. Earlier runs 31 and 32 stopped before completion, while run 33 used the final archive byte for byte. Run 33 reached 6.168 ms p95 in the meadow, 7.517 ms at the pool, and 5.927 ms in the cave at 1440p and eight chunks. Background load varied between these single runs. These figures are draw times.

Preview 09 is installed in MintRay-Lab as Halcyon-Native.zip. The selected archive and Iris configuration were preserved. A more photo-real material scene and temporal validation across the actual waterline are still needed before promoting the optional mesh.

---

# Halcyon Native Preview 08

**Lighting Contrast** defaults to 1.25. The main daytime beam is stronger, ambient fill recedes in the shade, and local sources have more headroom. The contrast change fades out around the sun-to-moon transition. The twilight regression test measures a luminance step of approximately 0.000001 across the horizon.

**Shadows.** High moves from 2048² to 4096² and from five to nine comparison taps. Ultra uses 6144² and 16 taps. The menu offers 8192². High skips the blocker search where the center and four surrounding comparisons agree. Receiver-plane depth correction tracks sloping faces across the filter footprint. On supported Iris builds, separate [raw depth and comparison samplers](https://shaders.properties/current/reference/buffers/shadowtex/) allow blocker-distance estimates and a variable filter radius. A small output dither runs even with film grain off to reduce display quantization bands. It cannot remove source-image banding or prove temporal stability across every scene.

**Water.** Crossing wave groups use slowly varying phase, height and direction, with steeper crests and irregular foam cover. Four overlapping short-wave groups break up the dominant crests on Medium and above. Shelter, river motion, rain impacts, optical depth and the selected pixel grid still apply. In a fixed synthetic 48×48-block sample, the directional slope variance ratio moved from 0.638 to 0.956. The largest windowed spectral peak fell from 5.74% to 1.44% of power across the sampled field. The measurements describe this fixture at one time. This study measures shaded slopes independently of actual surface displacement.

The build, optics, lighting, ice, and reflection checks passed. The original Iris sampler fallback linked in a 24-configuration matrix before the final refinements. Trial 26 exposed a duplicate variable in the optional raw-depth branch that this matrix missed. The final hardware-sampler matrix linked 1,186 programs in 24 configurations. [Compare the matched shadow and water scenes](../out/preview08-lighting-and-water.png). The shadow transitions show finer edge detail. Some glancing water reflections still form long highlights because the surface geometry remains flat.

The [Preview 07 control](../out/play-25/results.json) measured meadow, pool and cave p95 draw times of 5.222, 6.865 and 5.587 ms. [Preview 08](../out/play-29/results.json) measured 9.744, 10.855 and 9.144 ms respectively. Both used High at 1440p and eight chunks on the RTX 3070. These are single runs with background and tick-load variation. The higher shadow resolution and variable filter add work. Shadow Resolution remains independently adjustable in the Quality menu.

The [Preview 08 archive](../out/Halcyon-Native.zip) matches run 29 byte for byte. The isolated client completed the Overworld, Nether and End and captured 27 named views. Preview 08 is installed as the selected Halcyon-Native.zip in MintRay-Lab. The installation preserved Iris settings.

The [render roadmap](ROADMAP.md) covers directional lightmaps, trace and history requirements, ReSTIR SSGI, SVGF, water and lava displacement, volumetric coefficients, and separate Voxy and Distant Horizons test routes. Preview 08 focuses on direct lighting and water shading. HRC, expanded path tracing, physical water mesh displacement, and LOD integrations remain pending.

---

# Halcyon Native Preview 07

| Control | Implementation |
| --- | --- |
| Lighting → Voxel Light Propagation | A seven-dispatch compute chain seeds warm and soul emitters, then diffuses six steps over the local 64 × 32 × 64 occupancy grid. Two RGBA16F volumes consume 2 MiB. Solid cells block propagation. The flood term softens mapped lamp shadows in opaque Overworld terrain. |
| Lighting → Screen-Space Contact Shadows | Seven samples trace short sun and moon rays against opaque depth. A depth-aware resolve applies the mask only to the stored direct celestial light. The existing shadow map covers larger occluders and objects outside this pass's view. |
| Rendering Quality → Contact Shadow Resolution | 50%, 75%, or 100% dimensions for the contact buffer. The scene, depth, and UI retain the loader's main resolution. |
| Materials → LabPBR Terrain | Tangent-space normal reconstruction, material AO, perceptual roughness, dielectric F0, eight hardcoded conductor IDs and albedo conductors, porosity, thin-material transmission, emission, and an eight-layer atlas-bounded parallax pass. |

The new shading paths are opt-in. Contact shadows cannot see offscreen geometry. The flood field transports emissive light locally. It does not simulate sunlight bounce or trace specular reflections. LabPBR currently covers opaque and cutout terrain. PBR normal maps and depth data were exercised with synthetic GPU textures. An authored resource-pack scene is still pending.

Material channel definitions and conductor optical indices come from the [LabPBR 1.3 standard](https://shaderlabs.org/wiki/LabPBR_Material_Standard). The shader uses [Iris buffer directives](https://shaders.properties/current/reference/shadersproperties/rendering/) for the relative contact pass size. HRC and whole-scene render scaling remain pending.

Six build checks passed. Fourteen optics tests passed, including real compute dispatch through an aperture, closed-wall isolation, and LabPBR atlas decode and conductor math. Lighting, ice, and reflection checks passed. The Iris and OpenGL matrix covered 24 configurations, including the combined path and all three contact resolutions.

[Trial 22](../out/play-22/run.log) caught an Iris clear-color parser error. [Trial 23](../out/play-23/results.json) verified the combined routing in game and exposed a buffer-format warning. The final build uses Iris format names and applies the correct perceptual roughness before GGX squares it. [Final trial 24](../out/play-24/results.json) exercised all options together. The [scene comparison](../out/preview07-review.png) pairs the daylight, pool, and two-lamp views. Isolated 1440p GPU draw times at eight chunks reached 10.623 ms p95 in the meadow, 7.056 ms in the pool, and 6.267 ms in the cave. These are individual runs with different background loads. They do not isolate the cost of the compute or contact pass.

The tested archive is [Preview 07](../out/Halcyon-Native.zip), SHA-256 `663c1be1604891e0191d5ca3ce510fb0260e904c2b27115f8843fed4433b2602`. The active MintRay-Lab copy is locked by another process, so the new pack is available in the workspace ZIP. Native's existing reflection rays, water and ice optics, air volumes, photographic controls, diagnostics, rounded-cube and spherical planets, and silhouette smoothing remain available.

---

# Lamplight • Halcyon Native Preview 06

**Lighting → Local Block Light** enables an experimental Overworld terrain pass. The shadow pass records submitted opaque cells and groups nearby emitters in an eight-block world grid. Two rays per contributing emitter estimate visibility. Warm and soul sources use separate spectra. At the edge of the mapped volume and beyond the local radius, the pass fades into the existing block light. The shared occupancy image is 512 KiB. The coarse emitter image adds 1 KiB.

**Exposure Metering** adds Center Weighted and Manual modes alongside Eye Light. Center Weighted uses low-resolution scene luminance and clamps compensation to −1.25 through +1 EV. It meters each frame independently. **Ice Dispersion** optionally separates red and blue refraction samples through clear ice, with depth rejection and a two-pixel offset limit. **Diagnostics** adds White World, Opaque Face Normals, Depth, and HDR Luminance. White World preserves texture alpha, cutouts, metals and emissive faces.

The capture treats solid-stage geometry as opaque at block resolution. It can miss geometry that was never submitted, and it keeps one representative source per bin. Cutouts and translucent material do not block these rays. The directional term applies to terrain shading. Underwater lighting, moving entities, lava transport, and emissive reflections still use their existing paths. The option defaults to Off in all five presets while the implementation is evaluated.

An offscreen GPU test verifies full blockage, a two-cell opening, reverse traversal and a diagonal ray. Six build checks and the optics, lighting, ice and reflection suites passed. The Iris parser and RTX 3070 linked 1,029 programs across 21 configurations, covering all diagnostic views and simultaneous voxel water, local light, ice dispersion and scene metering. The coast study rendered with the default profile.

[Preview 05 control](../out/play-19/results.json) and [Preview 06 experiment](../out/play-20/results.json) use the same camera route and disable indirect light for a direct-light comparison. Both use isolated Minecraft Java 1.21.11 instances with Iris 1.10.6-vibris.3. The lamp fixture includes warm and soul sources, two solid posts, a turn to floor level, and removal of the warm source. [Compare the three paired scenes](../out/lamplight-comparison.png). In the experiment both posts interrupt the key light, the soul lamp lights the left side in blue, and the warm patch disappears after its source is removed.

At 1440p and eight chunks, cave p95 was 6.523 ms in the control and 9.187 ms with local lighting. Meadow p95 was 3.653 and 8.402 ms respectively. Pool medians moved in the other direction, from 7.642 to 3.734 ms. These single runs include changing background load. Repeat them and isolate the shadow pass from ray cost before setting a budget.

[Combined camera and lighting run](../out/play-21/results.json) completed all three dimensions with center-weighted metering, ice dispersion, local lighting and the default indirect pass enabled. [Ice capture](../out/lamplight-ice-meter.png) verifies the combined path in a daylight fixture with an opaque fence in front and a lantern beyond the ice. It does not isolate the two-pixel chromatic offset. Diagnostic views linked offscreen and still need an in-game visual pass.

The final ZIP matches the run's 132 shader files byte for byte. The other ZIP entry is the updated README. Installed as the canonical Halcyon-Native.zip in MintRay-Lab. The instance currently selects Halcyon-Native (2).zip. Iris settings and the legacy Halcyon archive were verified by hash.

---

# Undertow • Halcyon Native Preview 05

**Water Currents** in **Oceans and Rivers** defaults to **Surface**. Sloping water adds downhill ripples and moving foam. Surface direction comes from the geometric slope in world axes. The existing wind, rain, waterfalls and 16×16 effect grid still apply. Flat water receives no downhill term. **Off** removes the new current term.

**Voxel (Experimental)** records submitted material and height samples in a 64 × 32 × 64 integer image during the Overworld shadow pass. It adds a weighted downhill estimate from immediately adjacent wet cells. **Survey** colors wet samples by height and current and uses magenta for missing coverage. Both options require Iris custom images and reversed culling. The default Surface mode uses the same GLSL 330 rendering path without allocating the voxel image.

This is a local gradient estimate. Connected flow through flat sections, obstruction-aware foam transport, light occlusion and full-world voxel coverage remain research. A cell with no submitted geometry has unknown contents. Bubble columns retain water shading and are excluded from the downhill calculation.

The test driver adds a spectator channel with four camera headings, a fixed inlet, a lantern on a post and a dam that interrupts the stream. The GPU optics suite checks downhill direction under mirrored and rotated projections plus zero gradient on flat surfaces. The Iris/WGL matrix linked all 49 programs in 14 cases, including Off, Voxel and Survey.

[Preview 04 comparison run](../out/play-15/results.json) used the new driver and the archived Preview 04 renderer. At 1440p, the pool measured 4.029 ms median and 4.470 ms p95 at eight chunks. The moving route measured 6.206 ms median and 7.747 ms p95. [Preview 05 Surface](../out/play-17/results.json) completed the same isolated route and loaded all three dimensions. The pool measured 4.047 ms median and 5.033 ms p95. The moving route measured 6.065 ms median and 7.929 ms p95. The route hit 17.285 ms once at tick 108. The comparison run peaked at 13.709 ms at tick 301. Background GPU utilization and server tick delays varied. Use the recorded render distance for each sample. Treat these single runs as provisional.

[Channel comparison](../out/undertow-current-comparison.png) shows Preview 04 on the left and Surface on the right. It captures the shading change at one moment. The water phases can vary across runs.

[Survey run](../out/play-18/results.json) completed on the same Iris client. [Four overhead headings](../out/undertow-survey.png) show wet cells curling around the post with height bands anchored to the channel. Outside the local image, visible water is marked magenta. The dam capture shows the downstream surface receding. The survey confirmed coverage in this fixture. Complete geometry coverage and consistent timing on other scenes and devices still need measurement.

Survey reached 15.279 ms p95 at the pool. Its extra shadow geometry and diagnostic path need separate profiling before voxel mode could become a default. The local [Preview 05 ZIP](../out/Halcyon-Native.zip) contains the same shader bytes as both client runs. The MintRay-Lab copy is currently open in another process, so the installer could not replace the Preview 04 archive there.

---

# Tideglass • Halcyon Native Preview 04

[Compare Preview 03 and Preview 04](../out/Review.html) in a browser. This self-contained page includes 46 lossless game captures. Select **At the surface** to see the low-angle water fix. Select **Ice and lamplight** for the fence, leaves and lamp. Drag the divider over a feature or use the full-view buttons. The timing chart links to seven positions on the camera route.

## What changed

| Scene | What to look for | Implementation |
| --- | --- | --- |
| At the surface, tick 500 | The sky reflection to the right of the falls stays above the bed. The earlier capture showed dark serrated wedges. | `water.glsl` limits the wave slope projected toward the camera. `reflection.glsl` checks the depth of each contributing color tap and rejects false crossings. |
| Downpour, wet planks | The blue squares in the old view give way to softly lit square splashes. Rings perturb water and wet top faces. | `impacts.glsl` drives world-anchored radial disturbances. `splash.glsl` and the particle program shade the droplets with local light and fade them near the eye. |
| Under the canopy, tick 300 | Check the leaf silhouette against sky and the sharp pixels on the trunk. | `edges.glsl` estimates local coverage only at depth discontinuities. Haze now resolves in the composite pass before edge mixing. No new render target, jitter or frame history. |
| Ice and lamplight | The fence in front stays sharp. The background softens through the central pane, with patchy frost and trapped air. | `ice.glsl` applies refraction, wavelength-dependent attenuation, filtered transmission and grazing reflections to ordinary and frosted ice. Packed and blue ice are opaque. |

**Controls** — High remains the default. The surface grid is 16×16, the celestial bodies use curved cubes, and the film stock is Daylight. Photography → Silhouette Smoothing defaults to 0.75 with a true Off setting. Oceans and Rivers → Splash Lighting defaults to On. All five tiers preserve those choices.

## Test record

Minecraft Java 1.21.11, Java 21, Fabric Loader 0.19.5, Fabric API 0.141.7, Iris 1.10.6-vibris.3, Sodium 0.8.6, Ryzen 7 3700X, GeForce RTX 3070, driver 617.42. The [isolated client](PLAYTEST.md) built separate temporary worlds and exercised all three dimensions. The script verifies the camera pose and framebuffer on each of the 1,200 sampled draws. The camera route crosses the waterline twice and ends with a five-second hold at 20 ticks per second. Camera positions match. Clouds, water, particles and the animation clock can differ. Only the seven named route frames were saved per run.

- [Run 11](../out/play-11/results.json) used Preview 03, SHA-256 `8b122cf8c66d5aa41285bf3e320a6917c40ce80f84802275d5e54b52440b9862`. [Run 13](../out/play-13/results.json) used Preview 04, SHA-256 `4d79ed667b26abb11f748ea627e2feabf485d867126e88a62fc455634af9b6dc`. The camera driver SHA-256 is `100813d94d878df7ffef7a2e2b39d87910c4c6c2dccb70c488f2a81a02559243`.
- A first intermediate build failed to link when the display program no longer declared the camera uniform. Restoring the shared declarations fixed the link. In run 12 the jagged reflection was gone but fading all nearby particles left intrusive blue squares. The final version confines the light adjustment and near fade to the splash selection.
- All 28 automated tests passed. The suite includes six packaging and routing checks plus 22 offscreen GPU checks. Of 262,144 deliberately challenging facet and angle combinations, 87,670 previously reflected into the wrong half-space. The revised test found zero. Stray red contribution from a bright foreground strip and confidence in a missed ledge both dropped to zero in the fixtures.
- The moving synthetic diagonal had cumulative squared error 15.009 before smoothing and 3.833 after smoothing against 32×32 subpixel coverage. The tilted checkerboard and axis-aligned control were unchanged. A lit-background ice test returned mean linear RGB (0.767, 0.832, 0.847) at 0.1 blocks and (0.307, 0.467, 0.512) at 1 block. A 50× foreground stripe did not leak through the pane.
- The target Iris validator processed 125 shader sources, 20 menu controls and five profiles. All 539 program links and 1,078 stages passed in 11 configurations including minimum and maximum controls. A second Iris checker passed 49 of 49 programs in each of ten configurations with matching links reused. The five quality profiles were compile-tested. The full game route used High and the separate no-bounce control.
- The [noon](../out/coast.png), [marsh](../out/marsh.png), [sunset](../out/sunset.png), [storm](../out/storm.png), [cube](../out/orbit.png) and [round](../out/orbit-round.png) studies are synthetic. The comparison page exclusively uses in-game captures.

## Rendering cost

OpenGL draw times in milliseconds at 2560×1440. The three stationary views use 24 warm-ups and 96 measured draws. During the moving route one extra draw per client tick is timed outside screenshot capture, simulation and window presentation. Results include GPU command delivery stalls. They cannot establish gameplay FPS.

| View | Chunks | 03 median | 04 median | 03 p95 | 04 p95 | 03 p99 | 04 p99 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Coast | 16 | 4.397 | 4.478 | 5.626 | 6.202 | 6.195 | 6.758 |
| Pool | 8 | 4.145 | 5.579 | 5.139 | 10.173 | 5.776 | 11.768 |
| Cave | 8 | 2.798 | 3.637 | 3.790 | 6.640 | 4.412 | 7.260 |
| Route | 8 | 3.948 | 4.232 | 5.041 | 7.381 | 5.648 | 8.201 |

The median of the rainy route increased by 0.284 ms and p95 increased by 2.340 ms. In [run 14](../out/play-14/results.json) the same ZIP with indirect samples set to zero measured 3.573 ms median, 5.856 ms p95 and 7.020 ms p99. The shallow reflection wedge stayed clear in both 04 captures. The background light behind the ice remained visible and the opaque fence retained its contrast.

Treat the differences as provisional. Run 13 had one isolated 16.446 ms draw at tick 289. Run 11 had two draws above 12.5 ms at other positions. The intermediate run peaked at 11.808 ms and the no-bounce run at 9.582 ms. The single slow draw did not recur at the same point. Each condition ran once. The test server logged occasional tick delays. The source export includes raw timestamp deltas for runs [11](../out/play-11/motion/timing.json), [13](../out/play-13/motion/timing.json) and [14](../out/play-14/motion/timing.json).

The fixed 1440p synthetic storm also showed high variability across identical settings. The display pass with silhouette smoothing measured 0.188–0.208 ms median over four High trials versus 0.182–0.184 ms with the control off. In the second sweep, GPU utilization was 48–78% in the seconds before the synthetic workload and reached 99% during the sweep. Total GPU use during 25 samples of the no-bounce game route ranged from 37–50% and memory use from 3,250–3,405 MiB. Those figures include other workloads. The tests do not isolate a cause for the slowest game draws.

## What remains

The grazing water view still shows large projected grid cells close to the eye. Screen-space effects lose offscreen sources and can break up among thin leaves. Ice assumes at most one block of thickness and cannot resolve stacked transparent layers. Rain rings use an exposure estimate and are independent of sprite positions. [Iris particle IDs](https://shaders.properties/current/reference/miscellaneous/particle_properties/) have a separate branch covered by a shader probe. This client used the older fallback. A local check of the 254 vanilla particle textures found the three opaque splash colors only in the four splash sprites. Custom art that reuses those colors can opt out. No textures were copied into the pack.

The 130-file ZIP installed alongside the original in MintRay-Lab matches run 13 byte for byte. The previous Native build is in `out/previous` locally. Iris still selects `Halcyon.zip`. The hashes of that archive, its settings and the Iris configuration were unchanged. This build remains a local experiment.

Next, repeat the 60-second route three times per build on an idle GPU with synchronized device telemetry. Profile the pool first. Compare the 14-sample and zero-sample modes under identical load. Check the wet film on leaf silhouettes during a turn, then test overlapping glass, a moving entity behind ice, the hand, breaking particles and shader reload. Other GPUs, custom resource packs and gameplay FPS are unverified.

This is an independent, AI-assisted local preview. No code or assets from other shader packs were used. No public release or license assignment was made.
