# Halcyon Native • Rendering roadmap

**Start here each session.** Read [the latest test record](STATUS.md), then [the design guide](DESIGN.md). Use [the earlier experiments](EXPERIMENTS.md) for the river model, lamp tests, references and research decisions. Follow [the isolated playtest](PLAYTEST.md) for real captures. Keep this page current when a task changes state.

## Preview 31 · Vanilla Ultra

- [x] Pair the new 16×16 style with Max and LabPBR for a clean install. Keep quality and style independent. Verify the map cap on a 64-pixel synthetic tile and a negative world coordinate.
- [x] Darken the End sky and add separate color, weather and crater maps. Check the terminator, color contrast and animated layers on both silhouettes.
- [x] Inspect an upward view of sideways timber, a wall with cobble variants and planks, a root collar and the flower bed. Compare shader behavior at both ends of detail falloff.
- [ ] Check a dense moving canopy with a real resource pack. Inspect shadow fidelity on branches, the transition back to leaf sprites, and material seams with a nonstandard atlas. Repeat the quality measurements on the final renderer before drawing frame-rate conclusions.

## Preview 30 · Quality presets

- [x] Replace the five old tiers with Potato, Medium, High and Max. Keep the Preview 30 High default and preserve the selected film, exposure, sky shape and surface grid when switching tiers.
- [x] Add separate shaft brightness and sample controls. Check zero, normal and doubled strength against the same fog transmission. Extend shadow filtering to 25 and 36 paired taps, with a wider blocker search.
- [x] Audit slider endpoints and spacing. Keep prior option values selectable. Provide small exposure steps, close focus distances, lower water displacement, more shadow resolutions and a separate shadow range in blocks.
- [ ] Time the same four camera paths on integrated graphics and a second discrete GPU. Measure memory changes over five profile switches without restarting the game and check moving foliage with the 10K map. See [current evidence](STATUS.md).

## Preview 29 · Lava and Nether lighting

- [x] Compare the same lake and falls with fixed exposure. Separate drifting crust, hot openings and falling strands from the stationary mineral seams of magma. Use eight close-ups to inspect motion.
- [x] Keep basalt readable at low block light. Let a soul lantern light the floor blue beside a warm lantern, then remove both and check the return to ambient light. Include a low-cost surface mode and a switch for disabling the local volume.
- [x] Exercise the volume with multiple sources, an intervening wall, shifted camera coordinates and removal of emitters. Check the result on a live client in a constructed basalt delta. See the [Nether comparison](../out/Nether.html).
- [ ] Turn away from a light in a natural warped forest, then cross a chunk boundary near a portal. Record the indirect light view and the final image. Check for sudden light loss on walls that stay visible. Identify which translucent or culled sources never enter the opaque pass before considering any history for the grid.

## Material realism

### Preview 28

- [ ] Separate vegetation generation from dense walls. Retain the 3D roots and grass in the collar view while reducing the [measured brick cost](STATUS.md#measurements) in `tools/terrain_bench.py`.

- [x] Raise faces and sink joints on five masonry families. Keep coplanar courses connected and boundary edges sealed. Test positive and negative displacement across 26 ordinary families.
- [x] Resolve normal, occlusion, height, smoothness, reflectance, porosity or scattering and emission separately. Carry authored height beyond the named block families on full solid faces.
- [x] Extend the log foot into a mesh along soil and add wind-bent blades on nearby turf. Retain the distant root traces and protect authored posts.
- [x] Move the End giant closer. Resolve rings, transit and limb from the same perspective ray. Add three storm systems, upper banks, a dust volume and optional local lightning.
- [ ] Orbit a two-by-two trunk beside a grass ledge. Inspect the fraying blades and raised roots against the original shadow near the 5.6 and 7.3 block cutoffs. Record frame times in a full forest and a dense brick street.
- [ ] Compare a mixed atlas in the client with a neutral center, edge-only height, a mapped log cap and a plain side. Verify grass and authored terrain around both posts. Test oblique views at the largest planet size during a moon transit.

### Preview 27

Use the [matched camera views](../out/Grain.html) and [material guide](LAND.md) together. Both sides of the comparison use mesh displacement.

- [x] Match rounded rims across log faces, caps, stack joints and all three axes. Preserve the square contact at hidden foundations. Displace bark independently of stripped fibres.
- [x] Fan the base into separate buttresses, match their tips to root traces on dirt and turf, and break up the grass contact with individual blades.
- [x] Build five brick profiles with recessed joints and use material-dependent normal bevels at other exposed full-block edges.
- [x] Give 14 single-block flowers separate shapes on the visible and shadow passes, including four tulip colors and four clustered or layered blooms.
- [ ] Move from a low side view to directly overhead. Compare the depth and clipping of flower heads against the crossed planes. Check scale, stems and leaf attachment in wind. Extend the botanical treatment to peonies, lilacs, rose bushes, sunflowers and ground cover after testing paired upper and lower blocks.
- [ ] Test a double-width trunk, mixed wood and slab neighbors, buried posts, fences and stairs at sunset. Compare the displaced silhouette against the original shadow caster and check the transition across 7.5–15 blocks. Verify material relief and light leaks with modded and mixed-resolution atlases.

### Preview 26

- [x] Remove the bright horizontal weathering stripe across stacked logs. Use [Bark and roots](../out/Woodgrain.html) and select **Stripped join**. Test the width of the bright band as well as the sharp discontinuities measured in Preview 25.
- [ ] Recheck wear in motion on all three log axes, especially where cut ends meet boards and under low evening light.

### Preview 25

Use [Preview 24 against 25](../out/Grounded.html) for bark, flowers and grass. Then use [parallax against displacement](../out/GroundedDetail.html) to isolate the change in depth. The [land guide](LAND.md) describes each control.

- [x] Separate stripped timber from ridged bark, keep plant and shadow silhouettes in agreement, and reduce seams between adjacent natural tiles. Measure two joins on the upright oak.
- [x] Compare sand beside turf, grass beside rock and upright bark beside stripped timber. Verify base widening on soil. Check traces on the neighboring surface.
- [x] Extend the generated material families. Verify near mesh displacement in the running client and zero tessellation evaluations in the default mode. Test shared mesh edges and the original shadow plane.
- [x] Measure directional penumbra growth, limit returned light at both surfaces and test an intervening wall with a colored donor.
- [ ] Refine the square pollen centers on daisies and the last regular tufts along straight stone. Check thin stems against both sky and dark grass.
- [ ] Walk the edge of the material volume, a partly buried trunk, a player-built post and a grazing cliff. Compare the same scenes with mixed authored and vanilla sprites. Check temporal stability and the cost of the High preset.

Preview 24 introduces [Foundry Materials and Fields](FOUNDRY.md). Blood generates one reusable field per material family. The shader reads bounded slope, pigment and mask data for nearby rock, wood, grass and sediment. Compare [the 14 matched views](../out/Foundry.html) with Preview 23. Check the two axes of the log, then the grass and the sunlit sand. Keep the [Preview 23 comparison](../out/Realism.html) for the earlier foliage, lava and orbit changes.

### Foundry acceptance

- [x] Repeat the bake with Blood, verify the checked-in bytes, validate tile wrap on the GPU and preserve the procedural setting.
- [x] Remove the visible weave from the first turf experiment and break up the cellular outlines on rock. Compare both versions in the quarry and meadow. Benchmark both detail settings against the procedural path.
- [ ] Test a walk at grazing angles, including the distant transition and a long cliff. Check for flicker at the edge of the close detail band before widening it.
- [ ] Compare mixed 16-pixel and high-resolution resource packs with authored LabPBR normals. Verify that original block colors and surface maps win whenever the material is authored.

Walk past a tree at the 12-block foliage transition with Natural, Fine and Off. Check for boiling along shallow slopes, sliding markings, a floating contact shadow and ragged alpha coverage. Also inspect a large continuous cliff across the mirrored detail boundary. A synthetic distant-camera test cannot measure temporal shimmer in play.

## Land, light and photography

Preview 22 covers the eight stages in the [land and light guide](LAND.md). Review [standard against detailed](../out/LandDetail.html) and [the transit and hand studies](../out/Transit.html). Start with the stained window, shaded floor and dark room. Check the shadow of a moving crown and a narrow pillar from both sides.

Next, run a continuous walk from bright terrain into a torchlit cave. Hold the same torch against the left and right screen edges and pass a one-block pillar. Compare both directions before changing the depth trace. Test left-handed play, the first-person hand, offscreen blockers and the transition from copper to waxed copper. Keep foliage and shadow motion locked. Check a natural desert and a high pass on a longer draw distance before tuning the terrain effects further. Repeat the stationary and moving measurements with particles enabled and disabled in reverse order. Prioritize the meadow and cave median cost and the tail of the detailed cave run.

## Biomes and dimensions

Preview 20 brings the warm evening light, shadowed cloud folds, snow and stone, glacial seams and breaking wave colors together in [31 matched views](../out/Landscapes.html). Use [the surface comparison](../out/Surface.html) to separate the look of the default grid from the shape of the swell. [Capture instructions](PLAYTEST.md#landscape-comparison) include a repeatable comparison with film off. Prioritize the ice edge and the passage through low cloud on the next route.

Use the [environment master plan](ENVIRONMENTS.md) for the proposed build order, [65 biome directions](BIOMES.md) for individual test scenes and the [reference atlas](REFERENCE_ATLAS.md) for the visual reasoning. Preview 17 begins the cold inlet and warm lagoon pair. Review [the nine views](../out/Climate.html) and the [climate probe](PLAYTEST.md#climate-comparison).

Preview 19 adds [two natural flights](../out/Flight.html), one from snowy taiga to jagged peaks and one from a grove to the frozen ocean. Compare the smoother biome response with its target on each leg. Check the glacial ice at the last two coastal stops. Next, climb through the entire upper cloud belt and descend in one continuous pass. Compare a sheltered channel with open water, including the waves at the ice edge. Repeat the reflection check with live Distant Horizons terrain.

The [fixed altitude study](../out/Altitude.html) covers both banks at five heights. Preview 18 reduced the cost of the isolated fog calculation for terrain, sky and reflection rays. In [the rainy inlet](../out/Inlet.html) the faster build changed with launch order. Keep the 8% median and 10% p95 overhead targets open. Repeat the [same-build option comparison](PLAYTEST.md#atmosphere-performance) in both orders on an idle GPU before adding more samples.

## What the player should see

Stand on the pier as a storm clears. A warm reflection breaks around a post, follows the current, then disappears under the deck. Cool light reveals gravel through a gap in the foam. Behind the player, a lantern lights wet stone and fades sharply at a doorway. Walk inside. The camera settles gradually and a thin amber line remains on the pool. Every part of that shot should hold together in motion, in the default resource pack, with film effects bypassed.

Keep the scale and silhouettes of the blocks. Pursue photographic realism in **how light travels**. A bright object needs a source, a shadow needs a blocker, haze needs distance, and moving surface detail needs a direction. Use the following references from the user as the art review for every milestone.

| Reference | Preserve | Reject |
| --- | --- | --- |
| Noon lake and dock, 18.29.28 | A transparent teal shelf over pale gravel, deep cobalt offshore, sparse square glints breaking around posts | Parallel stripes, a white border on every block, reflections crossing reeds |
| Dive and ice, 18.05.38 and 18.27.20 | Silver viewing cone, soft cyan shafts, deep blue ice with internal fractures and milky seams | A glowing blue slab, caustics on dry land, cracks sliding with the camera |
| Storm and savanna, 18.35.23 and canyon reference | Separate ridges in golden dust, cold tree shadows, torn whitecaps under deep rain clouds | Uniform color washes, blown cloud edges, rain crossing roofs |
| Lava fall and cave, 18.37.09 and 18.37.44 | A hot moving core with dark cooling islands, narrow gold reflections in sheltered water, readable cool rock | White lava, saturated green or purple stone, a glowing waterfall in shade |
| End panorama | Apricot storm decks falling into indigo, thin rose-gold rings, a smaller living world, violet mist between black island silhouettes | Neon contour, axial spikes, flickering ring gaps, sky shining through terrain |
| Open ocean photographs | Long crossing silhouettes, blue-green troughs, translucent crests and torn foam with calm water between groups | A regular sine train, glowing foam at night, a flat horizon in every shot, spray through rocks |

## Current position

**Immediate priority.** Follow [the weather and photography shot list](WEATHER_SKY_PHOTOGRAPHY.md) from the coast to a ridge above low cloud. Pan across a bright thin bank at fixed exposure. Check near-horizon march patterns before adding the glory. Compare a lit patch of fog with the same view from behind rock.

**Transport follow-up.** Review the [fixed-camera cave measurements](STATUS.md) and [matched wall captures](../out/Cave.html). Move into a corridor with a lamp that switches off as a door passes the camera. Hold exposure, render size and shadow settings fixed. Compare four bounces and reservoir replay at a matched GPU cost. Preserve the first-frame response when a wall becomes visible.

**Preview 25 is the current implementation.** Start with [the verified builds](STATUS.md). Keep High, rounded cubes and the 16×16 grid. Use [the transport study](TRANSPORT.md) to decide which high-cost options to compare. Make a matched test before moving any of those options into a preset.

| ID | Current implementation | Next check or change |
| --- | --- | --- |
| L1 | Weighted variable penumbra, contact pass, independently shaded sky and local voxel lamps | Time a moving low-sun sweep and dense lights. Repeat on another GPU family. |
| W1 | Crossing swells, guarded vertex motion, micro ripples, foam and windblown mist. Six-step local flow, backtracing, bubble columns and waterfall impact | Walk a negative-coordinate shore across two water levels at 8, 16, 256 and Smooth. Validate real rivers and stacked falls. |
| W2 | Snell window, absorption, chromatic transmission, caustics and optional disturbed night glow | Capture foreground reeds over beds at three depths and log red attenuation at fixed exposure. |
| N1 | Moving lakes and falls, crust, distinct magma, exposed heat and local reflection source tags | Add a controlled Nether wall and pillar fixture. The Nether has no connected voxel fog injection yet. |
| T1–T4 | 4×4 depth bounds, two or four diffuse bounces, reprojection, reservoir replay and a three-scale variance filter for incoming light in mode 4 | Measure moving-door error and light removal in game. Time tracing and filtering separately. Test a lower-cost replay budget against four bounces before enabling any path in a preset. |
| R1 | [2D GPU comparison](CASCADES.md) complete | Keep HRC out of the runtime until cost and error beat the direct control together. |
| M1–M2 | Material maps across more draws, terrain parallax, screen reflections and nearby voxel emission fallback | Test actual authored LabPBR tiles on hands, translucent draws and entities. A live local color capture with expiry remains open. |
| A1–A2 | Shared scattering, propagated lamp haze, sunlit rain curtains, partial bows, cloud fringes and two altitude layers driven by six biome responses | Test oblique cloud detail in motion, ridge shadows, canopy, shelter and distant shore. Check drainage, cave exits and dimension changes. |
| E1–E2 | Phase cycle, tilted stellar band with dust lanes, adjustable disks, beveled and round lenses with warped background | Check low-altitude stars across moon phases. Repeat the End capture with the spherical option, test timer wrap during flight and compare authored maps with procedural detail. |
| P1–P2 | Timed HDR shutter, optional Light Trails, film bypass, warm halation, adaptive meter and clipped temporal reprojection | Check resize, terrain disocclusion, camera cut and lens changes live. Test selective water exposure behind reeds. Full-scene scaling needs a separate geometry and depth strategy. |
| D1–D2 | Separate Overworld adapters. See [DH notes](PLAYTEST.md) and [Voxy pin](VOXY.md) | Investigate DH startup messages, test an actual far shoreline, then repeat on a separate compatible Voxy game build. |
| Release | Reproducible side-by-side archive, fixtures and regression tools | Audit assets and provenance, five reloads, 16-chunk trials and compatibility before public distribution. |

## Scene specifications

### L1 · Sharper light with smooth shadow gradients

**First pass implemented.** The raw solar profile, inclined receiver, six-axis lamp fixture, contact upsampling and static paired captures are in place. The optional block light retains scalar fallback at its boundary. The camera test crosses the pier in rain. A continuous dedicated shadow sweep, per-pass timings, blocker-distance and filter-radius views, independent voxel coverage checks and more GPU families are open.

**Shot** — pan across the low-sun fence, then step from the pier into a stone doorway. The shadow should meet the foot of the post cleanly and broaden across the sand. A single lamp should warm only the wall facing it.

1. Capture `penumbra`, `penumbraLow`, `lamps`, `lampTurn`, `lampRemoved`, `cave` and `pool` at High. Add a long smooth receiver and a six-direction aperture fixture. Lock time, camera, weather, exposure and stock. Disable grain and glow while measuring.
2. In `shadow.glsl`, `light.glsl` and the contact resolve, isolate raw map visibility, blocker distance, filter radius, receiver bias, direct HDR, skylight, block light, AO and bounce. Compare a linear scan line with final display RGB. Locate the first banded signal before changing filtering or output precision.
3. Stabilize the variable penumbra across cascade-free map distance and thin foliage. Apply contact rays to the direct term alone. Test 25%, 50%, 75% and 100% contact buffers at silhouettes. Compare 4096 High and 10240 Max against manual 6144 and 8192 settings.
4. Resolve the local lamp direction and sky accessibility separately. Blend the directional estimate with the vanilla lightmap using occupancy confidence. Preserve thin-leaf transmission and material SSS. Follow the same energy through direct, flood and screen-space GI to prevent double counting.
5. **Pass when** a known solid wall admits zero direct lamp samples, removing a lamp leaves no stale direct signal, the penumbra widens with separation and reveals no fixed terraces in a slow pan. Keep cool cave steps readable at locked exposure. Record shadow profiles and timing deltas.

### W1 · Currents, displacement and broken foam

**Shot** — watch foam part around one piling, accelerate through a gap and collect downstream. Remove the piling. Close the dam. The upper and lower pools must remain independent.

- Validate occupancy at four headings using `channel`, the companion directions, `dam` and `current`. Mark missing faces as unknown. Verify flow orientation against four placed slopes and distinguish bubble columns from normal water. Compare against [the flow study](flow.html).
- Relax velocity across connected wet cells of compatible height. Reject solid-bank flux and backtraces crossing posts. Keep standing water wind-driven, slope flow gravity-driven and open water responsive to crossing wave groups. Let shear, crest compression and impact seed transient foam. Drive spray and splash pixels from the selected surface grid.
- Preview 16 shares a bounded horizontal and vertical swell between the mesh, normals, transmitted rays and caustics. Fine waves are filtered by footprint. Review [the fixed ocean route](PLAYTEST.md#ocean-comparison) and [the captures](../out/Ocean.html).
- Next, compare displacement from a moving boat at the 21–30 block fade. Inspect lateral flicker at the waterline, foam persistence after a crest subsides, and windblown mist against rock silhouettes. Test an exposed river and a roofed pool near sea level. Improve shelter from surrounding solid cells before increasing the wave height. Keep stacked and dry corners pinned.
- **Pass when** the closed dam and isolated pool have zero imposed current, a removed block clears, and no cracks appear in a shoreline walk or double waterline crossing. Test Smooth, 8, 16 and 256 at negative coordinates. Capture an overhead flow view, a grazing pan and a dive.

### N1 · Lava and light in the Nether

Separate flowing lava and magma block IDs before procedural work. Preserve resource-pack color. Build slow convection and torn cooling plates on lakes, gravity-aligned streaks on falls and static fracture emission on magma. Tie emissive radiance to the exposed hot fraction. Use a connected source estimate before injecting lake light into nearby fog. Validate Nether occupancy independently of the Overworld shadow pass.

**Pass when** `nether` and the lava cave retain red, orange and dark crust at fixed exposure. The fall moves downward, a magma block stays still, and a solid pillar blocks the local glow. Check that sky fill, soul light, the hand and portals retain distinct colors.

### T1 · A shared depth and history test

Start with opaque vanilla terrain. Store nearest valid linear view depth and conservative min/max levels for hierarchical screen-space ray tracing (SSRT). Keep sky, hand, transparent surfaces and unknown geometry separately identified. Use the original frozen HDR donor. Reproject the current world position into the preceding camera and reject invalid UV, depth, normal and material changes. Treat animated geometry conservatively until motion is reliable.

Show current depth, projected history, rejection reason and hit confidence. Test the camera crossing a fence, teleport, resize, FOV change, dimension switch and reload. A revealed wall must take its current color on the first visible frame. Check memory and cost before enabling any history consumer. The one-pixel adaptive exposure meter cannot serve as geometry history.

## Follow-on work and acceptance tests

### Light transport and materials

| ID | Work and prerequisite | Evidence to advance |
| --- | --- | --- |
| T2 | After T1, compare the current short SSGI ray and spiral exchange at equal time. Add hierarchical long-range screen-space path tracing (SSPT). Introduce two, then four diffuse bounces with bounded throughput. Give a miss a measured sky, probe or voxel source where available. | Warm wall, dark corridor, red donor leaving frame and flat white wall. Compare linear color with a high-sample reference. Log hit distance, bounce energy and rejected hits. No feedback gain on a uniform wall. |
| T3 | After T1, implement SVGF on noisy indirect light. Accumulate luminance moments and history length, derive variance, then filter using depth, normal and material edges. Keep direct shadows and albedo sharp. | Compare variance at rest with error after a camera turn. Measure the first frame after disocclusion. Reject light trails across a moving door, waterline or item. |
| T4 | After T2 and T3, prototype ReSTIR GI. Track sample identity, proposal density, target weight, count and normalization. Revalidate visibility during temporal and spatial reuse. | Compare reuse off, spatial only, temporal only and combined at equal GPU cost. Compare mean energy to independent samples over multiple seeds. Reject biased brightening or an emitter surviving removal. |
| R1 | Independently compare ordinary radiance cascades, holographic radiance cascades (HRC), flood fill and a direct ray reference in the same cave slice. Only attempt a 3D implementation if the slice improves error at matched cost. | Record thin-wall leakage, corner brightness, memory and GPU time. A second floor and vertical shafts must pass before world integration. Keep this experiment independent of T2. |
| M1 | Validate the full LabPBR input range with authored test tiles. Check hardcoded metal (HCM) codes, F0, normal handedness, roughness, porosity, SSS, emission and parallax. Extend beyond terrain one render layer at a time. | Compare vanilla and authored materials in dry, wet, direct and grazing views. Check missing maps, atlas edges, hands, entities and translucent blocks. |
| M2 | After T1, combine resource-pack reflection response, roughness-filtered screen hits, small local reflection captures and sky. Limit refresh rate and reject stale or enclosed probes. | Rotate a lamp out of view beside water, gold, wet stone and ice. Track reflected luminance, confidence and update cost. No sky leaks into a sealed room. |

### Weather, sky and photography

Preview 21 connects these systems in a [coastal sequence](WEATHER_SKY_PHOTOGRAPHY.md). The [comparison route](PLAYTEST.md#weather-and-camera-comparison) separates the pack change from the camera and shutter controls. The shot list ranks the next three experiments and gives a rejection test for each. The original acceptance criteria below remain open wherever the [build record](STATUS.md) lacks direct evidence.

- **W2 · Submerged optics.** Match the surface slope to Snell’s window, refraction, absorption, dispersion and caustics. Test one-, three- and eight-block beds and an opaque foreground reed. Red attenuates first, the critical angle stays near 48.6°, and the same surface crosses the eye without a doubled fog layer. Add optional night bioluminescence localized to disturbed water. Calm water must remain dark.
- **A1 · Light in air.** Share wavelength-dependent Rayleigh scattering, Mie scattering and absorption coefficients across sky, terrain, water reflections and volumetric fog. Add bounded visible local lamps to the scattering integral. Test sun-only and sun-plus-sky tower pairs, a sealed cave, a dusty canyon and clear coast. Measure rim, notch and core separately in linear HDR.
- **A2 · Rain.** Use a shared wind direction for slanted rain, drifting cloud layers, spray and distant volumetric rain curtains. Scale the response by biome, shelter, porosity and drainage. Test a porch beside a puddle as a storm arrives and clears. A roof suppresses local rain and ripples. A distant headland fades progressively behind the curtain.
- **E1 · Celestial motion.** Check the Preview 11 giant, Overworld, satellite, sun, comet and optional lightning at the horizon, behind chorus plants, at both size limits and through timer wrap. Validate all eight Overworld moon phases and smaller sun and moon sizes in both shapes. Evaluate original generated surface maps for lunar detail and gas clouds against the procedural version. Track each asset’s origin and terms before inclusion.
- **E2 · Black hole.** Start with a grid of stars and a smooth lens deflection field, then add a dark central silhouette and a bent, depth-ordered accretion disk. Offer round and strongly beveled cube versions. Reject vertical spikes, hard mask seams and distortion of foreground islands. Keep the giant readable in a separate direction.
- **P1 · Camera.** Validate adaptive metering live from cave to noon at multiple frame rates. Give film a complete bypass, retain neutral tone mapping, and check highlight roll-off, focus, grain and halation. Add tripod long exposure in linear HDR with a real shutter interval and explicit reset on motion, lens change, reload and resize. A stationary gray target holds brightness while water streaks and stars trail only when moving.
- **P2 · Output.** After T1, compare silhouette smoothing against optional temporal AA and a real internal-resolution path. Test native, 75% and 50% with matching depth, particles, transparent edges and unscaled UI. Keep the current contact-buffer control labeled by what it scales. Expand White World and debug views to include separate light terms, velocity, occupancy, transmittance, roughness, history and timing.

### Distant terrain and release

1. **D1** — Pin a compatible Distant Horizons client in a fresh test instance. Add distinct solid and translucent paths. Convert each projection to a common depth before resolving nearer surfaces. Share fog distance, material response and water shading. Capture the terrain transition from above and below water at noon, sunset and in rain.
2. **D2** — Repeat independently with Voxy and its actual integration interface. Log supported versions and limits separately. Test distant water meeting vanilla terrain, a horizon pan, a rapid turn, render-distance changes and reloads. Verify the unmodded client again. Record a combined configuration only if it runs.
3. **Release** — Complete [scenes A–J](DESIGN.md#5-acceptance-route) with vanilla and authored textures. Test another GPU family. Verify every exposed setting, translations and reset behavior. Audit original sources, generated assets, licenses, ZIP contents and rollback. Keep genuine in-game captures separate from studies in the README and store listings. Public release requires explicit approval.

## Session checklist

- Choose one visible failure. Write the scene, hypothesis, control, hardware, exact ZIP hash and reason to roll back. Start with the earliest incorrect signal.
- Preserve the Preview 31 defaults of Vanilla Ultra, Max, 16×16 surface detail and rounded cubes. Keep lower quality tiers available with each style. Changes to optional paths require isolated tests.
- Run the build checks and relevant GPU fixtures, link every tier and dimension, then compare two fresh isolated runs. Save the best frame and the worst defect. Test a pan, sprint, stop and cut before claiming stability.
- Target High at 12.5 ms median GPU draw time on the RTX 3070 at 1440p and 16 chunks. Alternate three runs per condition when idle. Log p50, p95, p99, worst frame, per-pass cost and peak VRAM. Investigate repeatable median regressions over 5%, p95 over 1.35 times target, or growth across five reloads. An eight-chunk still run is a smoke test.
- Update [STATUS.md](STATUS.md) with what was built, linked, rendered offscreen and observed live. Name the exact missing evidence and next task. Update this page and the design table whenever defaults or priorities change. Keep all saves, logs, experiments and captures outside the runtime ZIP.
