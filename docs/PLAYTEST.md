# Reproducing real Minecraft frames

The local Windows test runs a Minecraft single-player client through Fabric's client GameTest API, with only Fabric API, its separate client test module, Sodium, Iris and the small scene driver built here. Each run creates a new game directory in `out/play-N`. The scene driver constructs its own world. All commands affect only that world. The runner does not use a launcher account, read the player's settings, open existing saves, place files in an actual instance or change the shader selected by the player.

## Local dependencies

This is workstation-specific developer tooling. A player only needs the normal runtime ZIP. Keep the test jars, compiled class files, game directory, Java arguments and logs local.

- Python 3.10+, a JDK with `javac --release 21`, and the existing PrismLauncher assets, game libraries and metadata on Windows
- Minecraft Java 1.21.11, LWJGL 3.3.3, Java 21.0.10, Fabric Loader 0.19.5
- Fabric API 0.141.7, client GameTest module 4.3.5, Iris 1.10.6-vibris.3 and Sodium 0.8.6
- A matching intermediary-mapped client cached by the local MintRay-Lab installation

`tools/playtest.py` lists precise file names. Recheck the intermediary names in `tools/NativeScene.java` when upgrading game versions. This program is a test mod only. Never put it in the shader archive or a normal play instance.

## Procedure

Pick a run number that does not exist. A previous directory causes a deliberate error to prevent accidentally reusing results. Run serially and leave the GPU idle for the timing sections.

```powershell
python -B tools/check.py
python -B tools/lighting_checks.py
python -B tools/optics_checks.py
python -B build.py
python -B tools/playtest.py 101 --chunks 16
python -B tools/playtest.py 102 --chunks 16 --vanilla
```

The last command is the comparison case with Iris loaded and shaders disabled. The shorter default run uses 8 chunks everywhere. The 16-chunk option measures the landscape at the larger distance, then returns to 8 before the constructed scenes and dimension changes. Read the actual chunk count beside each measurement.

- `frames/` contains 1600×900 game screenshots. Preserve originals for side-by-side review. Verify the meadow actually shows terrain, the central pool is liquid, the roof shades the water, the lantern emits light and the planet is present in the End.
- `run.log` records the selected profile, dimension pipelines, screenshot paths and timings. An offline test identity can produce account service warnings. This Fabric test module also requests an unsupported anisotropic-filtering value on this client. Keep those messages distinct from GLSL compile and link errors.
- `results.json` records the exact archive digest, frame names and timings on a successful run. Capture with the intended pack and settings. A successful exit only establishes test completion and the expected log and file evidence. Always inspect the frames.

Use `--lamplight 1 --indirect 0` for the direct lamp fixture, or `--camera-lab --lamplight 1` for center-weighted exposure, ice dispersion and colored lighting with the default indirect pass. These switches apply to the isolated run. Under `frames/` the `lamps`, `lampTurn` and `lampRemoved` views provide paired checks for color, occlusion and changes to the emitter grid.

Use `--systems-lab --camera-lab --lamplight 1` to enable Preview 07's combined flood field, LabPBR terrain, half-resolution contact shadows, voxel currents, ice dispersion, scene metering, and local colored lighting. This route uses vanilla Minecraft textures. The offscreen optics suite exercises authored synthetic LabPBR channels and wall-separated voxel flow.

## Compare two runs

After both runs succeed, run `python -B tools/review.py 101 102` with the Native run first and shaders-off control second. The script checks the build hashes, image sizes, scene lists and timing configurations. It embeds the original screenshots in `out/Review.html`. Open the file in a browser and use the slider, arrow keys or full-view buttons. Changing scenes preserves your comparison position. On narrow screens scroll the thumbnails horizontally. The viewer works offline. Keep it separate from the shader ZIP.

To compare lighting revisions, pass the baseline Native ZIP explicitly to a second run of the same scene driver. For example, the lab used the Preview 03 archive from an earlier test directory. Verify its SHA-256 before starting the comparison.

```powershell
python -B tools/playtest.py 103 --chunks 16 --motion --archive out/play-10/shaderpacks/Halcyon-Native.zip
python -B tools/playtest.py 104 --chunks 16 --motion
python -B tools/review.py 104 103 --previous
python -B tools/playtest.py 105 --chunks 16 --motion --indirect 0
```

The earlier archive is a local development artifact. Both sides of this comparison use shaders. The review requires matching scene driver hashes and different pack hashes for this mode. The default comparison mode expects the same pack with shaders disabled on the control side. The driver disables Fabric's client test network synchronizer to prevent a watchdog stall during startup. No network setting in a play instance is touched.

The optional `--motion` adds a 1,200-tick route at 8 chunks in rain before the ice scene. Run it on both sides of a comparison. Each tick moves the spectator along an interpolated route and checks the camera and framebuffer. One extra complete 2560×1440 draw is measured per tick with OpenGL timestamps. Screenshots at seven fixed ticks are outside the timestamps. The JSON file `motion/timing.json` stores raw nanoseconds, pose coordinates and summary statistics. Compare the route medians and tails alongside the three stationary samples. The chart shows medians over consecutive groups of twelve draws. A route lasts 60 seconds at 20 ticks per second, with real elapsed time depending on client speed. No frame history is inferred between screenshots.

Use `--indirect 0` for a separate control with the same ZIP. That switch writes a one-option sidecar inside the disposable directory only. Verify the custom profile in the test log. Never use it for either side of the default High gallery.

The review tracks the High defaults and camera arrangement above. If the preset, dimensions or test setup change, revise the caption and scene notes before generating a new comparison.

## Scene definitions

The driver uses normal world generation with seed 1, spectator mode, an invisible HUD and controlled weather. The shots on land use coordinates near 166.5, 82, 157.5. A high test platform at the origin isolates the water and shadow cases above terrain. One section covers a one-block gravel bed and another looks down through deeper water. Two stone spillways differ in shelter. A sealed chamber below includes a shallow pool, lanterns and lava. Three Overworld captures share a spruce pier at (6.5, 137.3, 4.5) and yaw 91, pitch 8. Golden hour uses time 11100, rain uses 6000 and the night scene uses 18000. These occur after all three stationary timings. The ice court at (5.5, 137, 22.5) faces a central pane with lantern and leaves behind it, solid packed and blue ice, adjacent glass, and a fence and leaves in front. The isolated world also visits a lava basin in the Nether and the westward sky in the End.

The scene is deterministic in layout. Fluid ticks, the precise position of clouds, dynamic particles and the shader time counter can differ. Compare spatial features in a crop or across multiple frames. Avoid exact RGB comparisons of moving surfaces.

A loader issue can look like a renderer issue. Fabric's square chunk predicate can wait for distant corner chunks indefinitely at larger render distances. The driver checks a disk one chunk inside the requested radius instead. After loading, it lets the world tick before capture. A timeout is a test failure. Investigate the logged dimension, camera and chunk center before increasing a timeout.

## What the timing means

For each measured scene, the client resizes its framebuffer to 2560×1440 and runs 24 warm-up draws. It brackets another 96 complete game renderer draws with OpenGL timestamps, then reads the results and restores the previous size. The median averages samples 48 and 49. The nearest-rank p95 and p99 are samples 92 and 96. Each measurement includes the work submitted between stamps and can reflect stalls in GPU command delivery. It excludes PNG capture, normal tick advancement, window presentation and travel. This is a stationary draw timing. It does not predict player FPS, worst-case frame pacing or performance in a full modpack.

Use the longer moving route in [DESIGN.md](DESIGN.md) before making a performance claim. Check GPU utilization and repeat across drivers and machines. Keep stock, grain, clarity and shape fixed when testing tiers.

## Climate comparison

Pick three unused run numbers. Use the same driver, default High settings, eight chunks, a 16×16 water grid and the fixed meter. The fixture changes biomes only in the disposable test world.

```powershell
python -B tools/playtest.py 301 --climate-study --archive out/previous/preview16.zip
python -B tools/playtest.py 302 --climate-study --debug-light 19
python -B tools/playtest.py 303 --climate-study
python -B tools/climate_review.py 301 303 --chart 302
```

Open [the paired viewer](../out/Climate.html). It checks the driver hash, settings common to both archives, chunk count and nine capture pairs before writing. Follow the same post, sand shelf and three headlands through the noon biome changes. The close views separate the shallow bed from the deeper channel. Use the rainy dusk frame for the timing comparison. Wave, cloud and precipitation phases can differ across launches.

**Biome Weights (19)** shows the live target above the eased response. Read left to right for cold coast, reef, dust, wetland, woodland and mountain. The check expects a mixed lower row four ticks after the warm to cold switch and at least 242/255 in the active column after settling. The fixture exercises five of the six columns. **Air Extinction (20)** can be captured in another run with `--debug-light 20`. Brighter surfaces have lost more light along the view ray. Inspect the near post, then the far wall. The chart excludes the final distance fade and rain curtains.

To check launch order, repeat the current build in 304 and the previous archive in 305. Append `--repeat 305 304` to the review command. The viewer keeps the original images and reports both pairs of medians in its footer. Use each run’s JSON to check the tail as well.

This is a controlled change under a stationary player. A walk across a natural boundary, a woodland interior and a dive under a roof are separate tests.

### Atmosphere performance

Use an archived baseline and a fresh build. All run numbers below are examples. Choose unused numbers and run these jobs serially. The offscreen comparison accepts Preview 17 through 19 archives. It keeps the archived sky, weather, noise, fog, lighting, surf, water and resolve code together so each uses the right ray origin. The isolated bank test holds the origin fixed. `--scene` also draws a fixed 1440p storm, including the water reflections. Check optical depth near the horizon, near fade and interval boundaries before interpreting GPU medians.

```powershell
python -B tools/air_bench.py --baseline out/previous/preview17.zip --scene
python -B tools/playtest.py 311 --climate-study --archive out/previous/preview17.zip
python -B tools/playtest.py 312 --climate-study
python -B tools/playtest.py 313 --climate-study
python -B tools/playtest.py 314 --climate-study --archive out/previous/preview17.zip
python -B tools/playtest.py 315 --climate-study --biome-air 0
python -B tools/climate_review.py 311 312 --repeat 314 313 --name Inlet
python -B tools/climate_review.py 315 313 --air-control
```

The [build comparison](../out/Inlet.html) pairs two archives with matched settings. The [option comparison](../out/AirControl.html) requires one archive with only `HN_BIOME_AIR` changed from 0 to 1. All three climate routes accept `--biome-air 0` and `--biome-air 1`. The setting also controls local water absorption and ripples. Treat the switch as a whole-feature control. The isolated benchmark measures fog alone. Capture a repeat of each control before deciding whether a small timing change is real.

### Natural biome flight

Choose three fresh run numbers. Use the same driver and eight chunks throughout.

```powershell
python -B tools/playtest.py 321 --climate-flight --archive out/previous/preview18.zip
python -B tools/playtest.py 322 --climate-flight
python -B tools/playtest.py 323 --climate-flight --debug-light 19
python -B tools/flight_review.py 321 322 --chart 323
```

[Open the flight comparison](../out/Flight.html). Use the wipe on the ridge to check how the trees separate from the rock. On the coast look for changes in the ice wall, especially at ticks 180 and 240. The two flights start separately in naturally generated terrain at time 10400 with clear weather. Each leg samples 241 camera poses and saves an image every 60 ticks. The driver rejects blocked or unloaded positions. It leaves the terrain, biomes and fluids alone.

The comparison checks the driver, settings, camera path and biome at each tick. For a same-build control capture the first run with `--biome-air 0` and the second with `--biome-air 1`. The optional chart requires the second archive with the same settings except for diagnostic 19. It measures the raw target and smoothed response on six channels. The graph follows the incoming mountain or cold coast value. The console reports the largest step across all six. A change in biome can leave the target unchanged.

The chart comes from a separate pass with GPU readback. Check elapsed time between samples before comparing steps. These intervals include game work and screenshot handling and cannot establish frame rate. Wind, water and cloud phase can vary between launches.

### Altitude comparison

```powershell
python -B tools/playtest.py 306 --climate-climb --debug-light 20
python -B tools/playtest.py 307 --climate-climb
python -B tools/climate_review.py 306 307 --climb
```

In this separate fixture a level camera faces a stone wall about 80 blocks away. The route sets plains, old growth pine taiga and jagged peaks around the camera in turn. It checks the client biome and camera position at each stop. The same two ledges and groups of trees fill the foreground. Open [the altitude viewer](../out/Altitude.html). At each of five heights, the centre 32 × 16 pixels of the diagnostic show the fraction of light lost in air. Compare the gap above the low bank, the much denser mountain belt and the clear view above both. The normal frames show the same sightline in a separate run. Cloud and mist phases vary. These are discrete stops, so judge transition quality separately in flight.

## Lighting comparison

The focused Overworld route uses clear skies, neutral color, manual exposure, zero grain and zero glow. It visits the concrete receiver twice at time 8200, then at 10600, turns around two lamps, removes the warm lamp and opens a six-axis light box. Normal daylight and cloud motion can still change. Reserve unused run numbers and compare the same settings. These examples use the archived Preview 11 as a control.

```powershell
python -B tools/playtest.py 201 --light-study --lamplight 1 --contact 50 --archive out/previous/preview11.zip
python -B tools/playtest.py 202 --light-study --lamplight 1 --contact 50
python -B tools/shadow_review.py 201 202
python -B tools/review.py 202 201 --lighting
```

The review writes a portable `out/Lighting.html` with lossless pairs. It checks the camera driver, ZIP digests and effective options. The numerical review measures 1600 × 900 display luminance at four fixed shadow transitions. Read the contrast and 10–90% width with the largest normalized step and RMS deviation from a straight contour. Lower contrast or more blur alone can improve a step metric.

Use `--contact 0` to disable the contact pass. The other choices are 50, 75 and 100. Add `--debug-light N` on Preview 12 or later to isolate solar visibility (5), direct sunlight or moonlight (6), sky fill (7), block light (8), screen-space occlusion (9), bounce (10), contact (11), or lightmap levels (12). Debug views precede transparency and the camera. A disabled pass displays black. The red channel in the levels view is block light, blue is skylight. Keep a separate beauty run for final comparisons.

The full route now moves back to the metal room and waits for loaded chunks before placing any blocks. A fixture placement failure invalidates the run. Use `--metal-only` for a short independent check.

## Preview 14 integration

Use fresh run numbers in place of these recorded runs. Start each command after the preceding client exits. Driver link batches affect timing.

```powershell
python -B tools/playtest.py 56 --archive out/previous/preview14.zip
python -B tools/playtest.py 57 --motion --systems-lab --cinema --transport 4 --night-sea --local-reflections --lamplight 1 --water-mesh 100 --archive out/previous/preview14.zip
python -B tools/feature_review.py 56 57
```

The slider compares the same archive and camera driver with 14 options changed together. It cannot isolate a single effect. Static draw times use 96 samples at 2560×1440. The moving camera only runs on the experimental side. Runs 56 and 57 used a final teleport that returned to the Overworld. The comparison excludes that frame. See the [rounded](../out/test-lens-1.png) and [spherical](../out/test-lens-0.png) studies for offscreen images.

- `--transport 2`, `3` and `4` select two-bounce, four-bounce and reservoir modes. `--cinema` adds adaptive metering and temporal smoothing. `--tripod 1` starts a one-second exposure. GameTest screenshots resize the framebuffer, which can restart the shutter. Check elapsed time using `tools/temporal_checks.py` and a stationary native-resolution capture.
- `--dh` copies just the pinned DH jar into the isolated game. Check for startup errors even if the frame list passes. Compare against an unmodded route with the same far shoreline. Use `tools/horizon_checks.py` to verify projection overlap.
- The [Iris render target rules](https://shaders.properties/current/reference/shadersproperties/rendering/) limit resized attachments to non-geometry passes. The contact resolution slider controls that pass only.
- For independent offscreen Voxy interface checks follow [VOXY.md](VOXY.md). Test Voxy and DH separately.

## Fixed-camera cave study and motion route

Use fresh run IDs. These are the recorded Preview 15 commands. Keep clients and GPU link jobs sequential.

```powershell
python -B tools/playtest.py 58 --cave-study --transport 4 --archive out/previous/preview14.zip
python -B tools/playtest.py 59 --cave-study --transport 0 --archive out/previous/preview14.zip
python -B tools/playtest.py 60 --cave-study --transport 3 --archive out/previous/preview14.zip
python -B tools/playtest.py 63 --cave-study --transport 4 --archive out/previous/preview15.zip
python -B tools/cave_review.py 58 59 60 63
python -B tools/cave_compare.py 58 63
python -B tools/playtest.py 64 --motion --systems-lab --cinema --transport 4 --night-sea --local-reflections --lamplight 1 --water-mesh 100 --archive out/previous/preview15.zip
python -B tools/route_report.py 64
python -B tools/playtest.py 65 --cave-study --transport 4 --archive out/previous/preview15.zip
python -B tools/playtest.py 66 --cave-study --transport 4 --archive out/previous/preview14.zip
python -B tools/cave_review.py 58 63 65 66
```

The cave route fixes position at (0.5, 114, 1.5), yaw 0°, pitch 15°, clear weather, time 6000, manual exposure and film off. The window and framebuffer stay at 1600 × 900 through 235 settling ticks and four frames five ticks apart. Resizing for each screenshot would interrupt temporal history. GPU timing follows separately at 2560 × 1440 with 24 warm-up draws and 96 samples.

The [comparison](../out/Cave.html) requires matching driver hashes, options, dimensions and reservoir mode. Click **Inspect wall 4×** and drag the divider across the stone. Check each capture, especially after the lava emits smoke. The [measurement script](../tools/cave_review.py) supports `--json` and reports five regions separately. The all-region row pools pixels. Treat its bright-outlier ratio and temporal RMS as proxies. Use the left wall to cross-check the smoke-prone ceiling. Never compare a single full-route screenshot as a settled history sample.

The last two poses in the full run should show the giant followed by the lens. The second teleport explicitly executes in the End. Verify the actual images after checking the log.

The [route report](../out/play-64/Route.html) links directly to the run’s frame and motion folders. Preserve those folders alongside the HTML. Each chart point represents the median of twelve GPU draws. The stationary stills do not correspond to a route tick.


## Weather and camera comparison

Build the two versions and keep each ZIP under a separate name. These examples use the local Preview 20 archive for the first run and the current build for all controls. Pick unused run numbers. Keep the camera driver unchanged across runs and finish each process before launching another.

```powershell
python -B tools/playtest.py 106 --weather-study --grid 0 --archive out/previous/preview20.zip
python -B tools/playtest.py 108 --weather-study --grid 0
python -B tools/playtest.py 109 --weather-study --grid 0 --without-film
python -B tools/playtest.py 110 --weather-study --grid 0 --weather-exposure average
python -B tools/playtest.py 111 --weather-study --grid 0 --weather-exposure trails
python -B tools/weather_review.py 106 108 --bypass 109 --exposure 110 111
```

The [weather viewer](../out/Weather.html) shows 14 pairs. Use a westward view for the light and an eastward view for the bow. Look at the start of rain, full rain, then the same view 47 ticks after clearing begins. The two night times are 114000 and 18000. The driver holds game time while wind, waves, particle motion and cloud animation continue. Each run measures clouds, full rain and new moon at 2560 × 1440. Captures are 1600 × 900. All weather runs force manual metering and enable bioluminescence. Omitting `--grid 0` keeps the default 16×16 grid.

The [film viewer](../out/Camera.html) compares six frames with Film Camera off and on. Exposure stays manual. The [tripod viewer](../out/Trails.html) shows four poses with a fresh one-second exposure after each camera move. It deliberately omits time changes at a stationary pose because a completed shutter holds its previous image. Leave the shutter off when comparing weather or reporting ordinary gameplay cost. To test the response to an identical highlight, run `python -B tools/temporal_checks.py`. A wave need not break at exactly the same moment in two launches.

Run `tools/rainlight_checks.py`, `tools/night_checks.py`, `tools/crest_checks.py` and `tools/lens_checks.py` individually with Python for the angular, lunar, light emission and film controls. Use `tools/check.py` and the full suite as well. The [shot list](WEATHER_SKY_PHOTOGRAPHY.md) describes the visual checks for each scene.

## Ocean comparison

Use new run numbers when reproducing these tests. The fixed-exposure study holds the surface grid, driver, camera angles, aperture and render resolution constant. The two builds can have different default mesh settings. The comparison checks both archive hashes against the recorded runs. It reports any differing common options other than displacement. One run with a higher wave strength and the smooth grid provides an additional close-up check outside that pair.

```powershell
python -B tools/playtest.py 67 --ocean-study --archive out/previous/preview15.zip
python -B tools/playtest.py 73 --ocean-study --archive out/previous/preview16.zip
python -B tools/ocean_compare.py 67 73
python -B tools/playtest.py 74 --ocean-study --ocean-strong --grid 0 --archive out/previous/preview16.zip
```

The driver opens on seed 1 over deep water near the origin. Check the lip against the horizon, look down for broken filaments, then compare two rain shots 15 ticks apart. The stones appear only after the clear-water and open storm views. Inspect the lee side of each outcrop, the dive below it, then the artificial pond. Verify the shallow bed stays visible and no foam outlines the edge of the local map. Each capture is 1600 × 900. A separate, stationary 2560 × 1440 ocean timing follows 24 warm-up draws and records 96 GPU samples. Different runs can start at different wave phases.

The open ocean test uses manual exposure without film or grain. The strong option also sets wave strength 2, clarity 0.75, six wave layers, 24 reflection steps, 12 cloud steps and nine shadow samples. The normal preset stays unchanged in the installed pack.


### Landscape comparison

Build once before starting. Use unused run numbers and keep the candidate archive fixed across all routes. These examples use Preview 19 as the baseline. Each side needs one archive and a common camera driver. Compare the near ice, low sun, stone under snow and storm crests with fixed exposure and film off.

```powershell
python -B tools/playtest.py 331 --ocean-study --archive out/previous/preview19.zip
python -B tools/playtest.py 332 --ocean-study
python -B tools/playtest.py 333 --climate-flight --archive out/previous/preview19.zip
python -B tools/playtest.py 334 --climate-flight
python -B tools/playtest.py 335 --climate-study --archive out/previous/preview19.zip
python -B tools/playtest.py 336 --climate-study
python -B tools/landscape_review.py --ocean 331 332 --flight 333 334 --inlet 335 336
python -B tools/playtest.py 337 --ocean-study --grid 0
python -B tools/ocean_compare.py 332 337 --surface
```

[Landscapes](../out/Landscapes.html) checks matching settings per route and exact flight poses and biomes. Omit the inlet pair to review just the flight and ocean. [Surface detail](../out/Surface.html) requires the same build with only the grid setting changed. Wind, wave and rain phases vary between launches. Use several views to judge persistent differences. Do not attribute an individual change in foam position to the grid.

### Motion preview

The optional reel reads the live framebuffer once per game tick and saves 60 images for each shot on worker threads. The driver records the monotonic clock when it requests each read. The encoder uses those intervals within a shot and cuts out the preparation time between cameras. It checks that 240 frames of 1600 × 900 video were written. Capture overhead can affect cadence. Keep this run separate from the paired timings. Use a new run number for future recordings.

```powershell
python -B tools/playtest.py 76 --ocean-study --ocean-strong --grid 0 --ocean-reel --archive out/previous/preview16.zip
python -B tools/ocean_reel.py 76
```
## Land and light

Preview 28 uses the same 23 poses. Run the standard builds first, then a separate control that enables LabPBR and selects the round planet with lightning. Only the planet controls affect the shape and discharge. For an isolated material comparison, omit both sky options. Keep the frame folders beside the linked viewer.

```powershell
python -B tools/playtest.py 441 --land-study --archive out/previous/preview27.zip
python -B tools/playtest.py 442 --land-study --archive out/Halcyon-Native.zip
python -B tools/playtest.py 443 --land-study --land-detail --land-option HN_LABPBR=1 --land-option HN_SKY_SHAPE=0 --land-option HN_PLANET_LIGHTNING=1 --archive out/Halcyon-Native.zip
python -B tools/land_review.py 441 442 --detail 443 --name Relief --linked
```

Use the root collar and wall close-ups for strand overlap, seams and mortar depth. Inspect the storm eye and rings in End islands. A still can miss the slow discharge. Run `tools/sky_checks.py` for the time-dependent check, `tools/root_mesh_checks.py` for geometry against supported and empty cells and `tools/terrain_mesh_checks.py` for shared relief and authored height.

The Preview 27 route includes 23 poses. Rerun the baseline with the current driver. For a comparison against Preview 26, explicitly enable Mesh Displacement there to match the new default. Use fresh run numbers and leave both frame directories beside the linked HTML.

```powershell
python -B tools/playtest.py 421 --land-study --land-detail --land-option HN_DEPTH_MODE=2 --archive out/previous/preview26.zip
python -B tools/playtest.py 422 --land-study --archive out/Halcyon-Native.zip
python -B tools/land_review.py 421 422 --name Grain --linked
```

Compare both trunk feet for sky leaks and the shaded log join for bright stripes. Follow the grass fringe into the soil and check the wall at an oblique angle. Inspect each flower at the stem, leaf attachment and crown. In Flower shapes the four featured species replace the four rightmost plants in the front row. For an optional same-build parallax comparison, run the new ZIP again with `--land-detail --land-option HN_DEPTH_MODE=1` and provide that run number to `land_review.py` with `--detail`. Near-ground checks include `log_geometry_checks.py`, `masonry_checks.py`, `edge_finish_checks.py`, `flower_checks.py` and `cluster_checks.py`.


For Preview 25, use four fresh run numbers. Use the same camera driver in all four. The first pair compares the same 18 views across releases. The controls change only depth mode or the local indirect sample count. The land route uses `--land-option HN_INDIRECT_SAMPLES=0` for the equivalent of the general route's `--indirect 0`. This turns off both local diffuse return and the occlusion estimated in that pass.

```powershell
python -B tools/playtest.py 321 --land-study --archive out/previous/preview24final.zip
python -B tools/playtest.py 322 --land-study --archive out/Halcyon-Native.zip
python -B tools/playtest.py 323 --land-study --land-detail --land-option HN_DEPTH_MODE=2 --archive out/Halcyon-Native.zip
python -B tools/playtest.py 324 --land-study --land-detail --land-option HN_INDIRECT_SAMPLES=0 --archive out/Halcyon-Native.zip
python -B tools/land_review.py 321 322 --detail 323 --name Grounded --linked
python -B tools/land_review.py 322 324 --name GroundedLight --linked
```

Check the meadow tessellation counter in the standard and displaced runs when pipeline statistics are available. Expect zero for parallax and a positive count for mesh. Inspect the snowy quarry for diagonal shadow bands and the grazing view for cracks. Compare the vertical post with stripped oak and the horizontal log on the sample wall. Inspect edges with Natural Borders off if a seam appears. The four focused probes are `terrain_mesh_checks.py`, `surface_checks.py`, `generated_checks.py` and `ground_edges_checks.py` under `tools`.

For the Preview 24 comparison, use a new pair of numbers and keep both frame folders beside the linked page. Omit `--linked` for a larger, standalone HTML file. Keep exactly the same driver and camera settings.

```powershell
python -B tools/playtest.py 211 --land-study --archive out/previous/preview23final.zip
python -B tools/playtest.py 212 --land-study --archive out/previous/preview24final.zip
python -B tools/land_review.py 211 212 --name Foundry --linked
```

In the viewer, choose Spruce and stone or Wildflowers for synchronized close-ups. Drag the divider across the grain or the turf at the same scale. Full frame returns to the whole capture. Switching scenes resets the framing.

Inspect the log for block-state parsing warnings as well as compiler errors. Run `tools/surface_checks.py` for the synthetic atlas, wood state filters and distant camera, `tools/botanical_checks.py` for plant coverage, `tools/heat_checks.py` and `tools/lava_checks.py` for thermal detail and `tools/space_checks.py` for the sky. The full discovery command includes these tests. Run `python -B tools/surface_bench.py` separately for a paired GPU timing of close-up pigment and relief. The Preview 23 procedural path and Foundry Natural and Fine alternate order in batches. To isolate the new texture in game, repeat the 212 command with a fresh number and add `--land-detail --land-option HN_FOUNDRY=0`. Pass that number to `land_review.py` with `--detail`. The independent draw uses a synthetic 16 × 16 sprite and fills a 2560 × 1440 framebuffer with one surface. It excludes scene geometry, shadows, motion and post-processing.

Use fresh run numbers. The first two archives in these examples live under the local `out/previous` directory. Replace their paths if needed. A comparator requires matching scene-driver hashes. Capture both sides with the same checkout. The land route freezes game time, sets Daylight film and fixed exposure, and leaves the default 16 × 16 grid intact. Each run uses a fresh single-player test world. The events route switches its disposable test player to Creative to equip items.

```powershell
python -B tools/playtest.py 201 --land-study --archive out/previous/preview21final.zip
python -B tools/playtest.py 202 --land-study --archive out/previous/preview22.zip
python -B tools/playtest.py 203 --land-study --archive out/previous/preview22.zip --land-detail --land-option HN_PATINA=2 --land-option HN_VEGETATION=2 --land-option HN_MOTES=2 --land-option HN_THERMAL=2 --land-option HN_LENS_STYLE=1
python -B tools/playtest.py 204 --land-study --archive out/previous/preview22.zip --land-detail --land-option HN_MOTES=0
python -B tools/playtest.py 205 --land-study --archive out/previous/preview22.zip --land-events --land-detail --land-option HN_ECLIPSE=1 --land-option HN_LENS_STYLE=1 --land-option HN_PATINA=2
python -B tools/land_review.py 201 202 --detail 203 --events 205
python -B tools/land_review.py 202 204 --name Particles
```

* **Land** compares fourteen pairs through the Overworld, Nether and End. Select the forest floor, glasshouse, vault, basalt or planet and wipe across the center. The last view, named `eclipse`, faces the End lens. The separate events route captures the solar transit.
* **LandDetail** compares one archive at two sets of options. Changes in plants, particles and atmospheric motion can occur even with identical camera poses. The study changes several settings at once. Use the single-switch run for particle cost.
* **Transit** presents six pairs from a single events run. Check opposite limbs before and after noon, the corona at totality, the warm torch in the main hand and the blue soul torch in the off hand. Check `dunes.png` and `dawnFrost.png` separately in the run's frames folder. A sandstone foundation must support the sand.
* Default timings cover `wildflowers`, `vault` and `caldera`. Events time `bothHands`. Each timing covers 96 stationary 2560 × 1440 GPU draws after warm-up. PNGs are 1600 × 900. Keep the rendering tests sequential and compare the same GPU, driver and view distance. Camera motion and real gameplay need a separate test.
## Lava and Nether lighting

Run the following on the same machine with the two saved builds. Use unused run numbers if the output directories already exist. Keep the driver link tests and both clients sequential.

```powershell
python -B tools/playtest.py 148 --nether-study --archive out/previous/preview28.zip
python -B tools/playtest.py 150 --nether-study --archive out/previous/preview29.zip
python -B tools/nether_review.py 148 150
```

The [split viewer](../out/Nether.html) checks the scene driver, render distance, poses and overrides. The thirteen captures cover the caldera, lake, falls, eight samples of drifting crust and the same room before and after removing two lanterns. Read the elapsed times on the slider, since each run starts at a different point in the animation. Check the cool and warm pools on the floor and verify that they disappear with their respective sources. Manual exposure and Daylight film keep the comparison consistent.

Use repeated `--land-option KEY=VALUE` arguments for a separate settings check. Only compare runs with identical options in the viewer. The 96 measured draws per scene use a stationary camera at 2560 × 1440 and eight chunks by default. The PNG captures use 1600 × 900. The study creates its own world. It does not measure traversal, new chunk generation or frame pacing while flying.

## Quality presets

Use unused run numbers. Close the isolated client before starting the next one. After the build, save the tested ZIP as `out/previous/preview30.zip`. The matching Preview 29 archive supplies the High control.

```powershell
python -B tools/playtest.py 152 --quality-study HIGH --archive out/previous/preview29.zip
python -B tools/playtest.py 157 --quality-study MAX --archive out/previous/preview30.zip
python -B tools/playtest.py 158 --quality-study POTATO --archive out/previous/preview30.zip
python -B tools/playtest.py 159 --quality-study MEDIUM --archive out/previous/preview30.zip
python -B tools/playtest.py 160 --quality-study HIGH --archive out/previous/preview30.zip
python -B tools/quality_review.py 158 159 160 157 --baseline 152
```

Each study reads its preset from the archive and checks the profile Iris reports. Manual metering fixes exposure for all four tiers. The viewer checks the saved options against their defaults and overrides, so an ignored shadow distance or invalid preset cannot quietly pass. It also checks that every tier has the same archive hash, driver, chunk distance and camera poses. The separate High baseline can use an earlier build. Keep the numbers after `quality_review.py` in Potato, Medium, High, Max order.

In the [quality viewer](../out/Quality.html), compare the birch and grass under grazing light. The turf should remain matte. Check that the shaft shadows follow the trees, that the contact shadow reaches the bottom of the post, and that the coast still shows a reflected sky on Potato. Expect wave positions and foliage movement to change between runs. Check the meadow tessellation count. It should be zero in Potato and Medium, and positive in High and Max on supported hardware.

The ocean and meadow each record 96 stationary GPU draws at 2560 × 1440 after warm-up. Test frame stability and memory separately when changing profiles in a live world.
## Style comparison

Choose two unused run numbers. Preview 31 adds an oblique underside view and a wall of cobblestone, mossy cobblestone, cobbled deepslate and two kinds of planks. The following commands reproduce a matched comparison across all three dimensions. Use the same ZIP for both runs. Manual metering and Daylight film hold the camera response fixed.

```powershell
python -B tools/playtest.py 161 --land-study
python -B tools/playtest.py 162 --land-study --land-detail --land-option HN_STYLE=1
python -B tools/land_review.py 161 162 --linked --name Styles
python -B tools/style_checks.py
python -B tools/style_review.py
python -B tools/study.py --scene orbit --round --width 1600
```

Open the four [style studies](../out/StyleStudies.html) and press 1–4 to inspect changes at a fixed instant. In [Styles](../out/Styles.html), check that board seams and stone edges stay in place as the pigment grid changes. Follow each log underneath. Inspect root tops, fern tips and petal shadows. In the End, confirm the cyclone, separate blue planet and crater relief remain visible. The offscreen sphere study uses the same six maps. It omits the voxel, contact and material buffers and does not measure gameplay.

The earlier [quality comparison](../out/Quality.html) uses Preview 30, where High was the default. To reproduce those older runs use that revision's archive, sources and driver. Preview 31 starts at Max with Vanilla Ultra and LabPBR enabled. Saved preferences take precedence.
