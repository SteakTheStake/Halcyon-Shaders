# Halcyon Native · Environment master plan

**Environment targets** · Minecraft Java 1.21.11 · [Biome directions](BIOMES.md) · [Reference atlas](REFERENCE_ATLAS.md) · [Renderer roadmap](ROADMAP.md) · [Build evidence](STATUS.md)

**Preview 17 progress.** The first implementation maps 46 Overworld biome names to six shared responses, with a neutral fallback. The [shoreline study](PLAYTEST.md#climate-comparison) covers a cold inlet, warm water, dust, wetland mist and the lower mountain layer. The [altitude comparison](PLAYTEST.md#altitude-comparison) checks the pine and mountain layers against plains. Air follows the player. Water absorption follows the local surface tint. The 65 individual scenes in the biome guide remain art targets. Shelter and moving boundary tests are still open.

## The first scene

Start at water level in a cold inlet at dusk. A single broken white line runs up the dark bank. The nearest pine stays sharp. The next headland is almost lost in rain. A strip of rock catches the last warm light above the cloud. When the player ducks beneath a pier, the rain stops striking the water under it, the reflection of the opening survives, and a lantern still reads amber.

**Build this shot first.** It combines the altitude layers of 01 and 04, the shelter of 13, the rain and shoreline of 15, and the reflected light of 22. The same controls should produce the opposite shot at noon in 11, where a reef is visible through calm turquoise water and a passing cloud cools the whole cove. If both views need separate display curves, revisit the light and water first.

## How to use the references

- **36 visible scenes, 360 observations.** Each numbered observation in the atlas has a proposed response. The number before the dot identifies the upload. For example, 15.6 means the sixth cue from the rainy fjord. Each biome has a specific light treatment, a surface or motion cue and a shot that could expose a failure.
- **One empty upload.** File 21 is transparent in every pixel. Its ten entries are independent compositing checks. It contributes no palette, subject, biome or inferred visual evidence.
- **Art direction.** Preserve the size of the dark or quiet part of each frame. A thin rim, a break in cloud, a warm window or a vein of lava needs a quieter neighbor. The strongest accent belongs to a visible source or a surface that can receive its light.
- **Scope.** The photographs and illustrations guide value, color, shape, motion and spatial scale. Arches, trees, monuments, spacecraft, cities and wildlife supply scale cues. Use existing scenery, player builds or silhouettes in test scenes. No copied models, photo textures or changes to world generation. Keep the user's source images outside the shader archive.

## Release order

| Order | Deliverable | Dependency and reason | Decision |
| --- | --- | --- | --- |
| 0 | Capture the control and probe environment inputs | Keep the moving-door lighting test on the existing roadmap. It checks the same light leaks that would spoil glowing mist. | Accept the neutral fallback before adding variation. |
| 1 | Cold inlet and warm lagoon | Air, water, shelter and basic ice response share the same light. This pair exercises the largest area of the frame. | Pass both at fixed exposure with one set of defaults. |
| 2 | Forest path, alpine flowers, dusty arch and mesa moonrise | Reuse the altitude, visibility and wind fields from the inlet. Change the material and airborne particles. | Show different depth and light behavior in grayscale as well as color. |
| 3 | Glacial tunnel, cave pool and Nether lava wall | Test local transmission and occlusion before adding lit spray or ash. | Close an opening or hide a source and remove its contribution. |
| 4 | Night beach, End bridge and ring crossing | Share sky visibility, pixel coverage and light direction. Extend the two existing sky shapes together. | Hold the same sky through a biome transition and during flight. |
| 5 | Richer storms and optional flourishes | Only after the stable sky, shoreline and material controls pass. | Keep storm trails, disturbed glow, ash particles and extra celestial detail separately switchable. |

## Shared rules

**One environment per view, with local exceptions.** Begin with the dimension, then a smoothly changing climate around the camera, then weather and sun angle. Evaluate position, height, path length, sky access, surface normal, material and nearby sources locally. Use actual foliage and water tint where available. The camera entering a swamp cannot turn a distant reef brown. An enclosed room cannot inherit the humidity of the treetops outside.

**Keep the light connected.** Derive sun, sky fill, cloud visibility and wind once per relevant direction and time. Feed consistent values to the sky, terrain, distant geometry, reflected sky, surface and underwater views. Integrate extinction to the visible hit. Apply each path segment once in linear HDR, then exposure, display mapping and optional film. Test a white block beside the subject to reveal unintended color casts.

**Blend physical controls.** Interpolate extinction, scattering strength, layer height, wind response, wetness and optical distance before evaluating lighting. Keep surface IDs discrete. Normalize overlapping climate weights. Start with a 1.5 second half-life on ordinary changes, compare 0.5 and 3 seconds on foot and in flight, and reset immediately on a dimension cut. These are trial values. Do not ease an actual roof edge, material boundary or underwater transition over seconds.

**Keep the systems small.** Reuse the existing shadow visibility samples and water fields first. Avoid one full-screen pass per biome. Share one family of parameters across related environments, then use the biome rows for specific differences. Start with ordinary play on High, the 16×16 water grid and rounded cube sky. Check Smooth and spherical bodies separately. Optional effects keep their current defaults until measured.

## Feature briefs

### Inputs · Read the environment

**Baseline.** `environment.glsl` receives weather, eye light, height, fluid state and fog color. The water path receives vertex tint and estimates marsh influence. That color is insufficient to identify every biome. The 65 rows are art targets. A verified per-surface biome map is still an open dependency.

**Build.** Preview 17 reads the camera biome using named Iris values in the pack properties and shares those weights through `climate.glsl`. The first trial uses `smooth(..., 9.0, 9.0)`. See [the readback](STATUS.md) for its measured response. Verify the remaining cases at a natural boundary, a cave directly below a forest, all three dimensions and a reload. Keep raw identifiers out of art settings. Defer exact distant-biome changes until a spatial signal exists.

**Review.** Display the selected family, raw and smoothed weights, sky access and active medium. Walk a boundary in both directions. Hold a fixed gray wall in view. Unknown or modded IDs must keep valid lighting, and a portal must clear the previous view’s weights and history. See the separate checks under 21.

### Air · Clouds at ground level

**Baseline.** `environment.glsl` already integrates height-dependent extinction. `sky.glsl`, `shafts.glsl` and `storm.glsl` supply cloud visibility, light access and precipitation. A valley floor and a summit can still need different fog ceilings.

**Build.** Add a low bank with a soft top and a higher, torn belt. Intersect both with the eye-to-hit segment and modulate the occupied interval using the shared moving cloud field. Try a 12–24 block low layer and a distinct 20–40 block high belt as starting widths. Vary the centers slowly with world position. Weight scatter inside the interval by local sun visibility. Folds in the cliff should cross the vapor in front-to-back order. Leave a clear gap between layers in selected weather.

**Review.** In 01–04 the same face can show wet slate, a clear spur and warm snow in one view. Use the rock, saddle and far ridge as three contrast probes. Ascend through both banks, then repeat under clear sky. Check for abrupt horizontal cuts, cloud shadows detached from cloud gaps, and a second application of fog on distant terrain. Track A1 and D1–D2.

### Woods · Forests and meadows

**Baseline.** `light.glsl` already transmits sunlight through material 105. That group includes grasses, crops, vines and leaves. `block.properties` also groups several minerals. Split classifications only when a visible response needs different behavior, preserving all existing material consumers.

**Build.** Separate crown, thin plant, blossom, opaque trunk and pale bark response. Keep the light behind a leaf linked to the same shadow test that makes the dapple on the path. Weight broad shafts toward humid gaps. Limit root darkening to actual contact. Bend tips under shared gusts with pinned stems and matching shadow motion. Preserve average blossom coverage and hue as stems fall below a pixel. Respect resource-pack normals, roughness and authored emission.

**Review.** Recreate the opening under the bridge in 13, the sunlit lane in 14 and the cool aisle between russet trunks in 16. Move sideways across bamboo and pull back from the flowers in 24. Trunks should break light shafts, flower patches should keep green channels, and clouds should dim both the shaft and its pool on the ground. Track L1, M1 and A1.

### Water · Living shorelines

**Baseline.** Preview 16 already displaces the mesh and links crossing swells, micro ripples, contact foam, spray and local flow. `water.glsl` has optional disturbed plankton. The missing distinction in 11, 13 and 15 is how much wind reaches the water and how far light travels below it.

**Build.** Use valid connected wet cells and obstacle coverage to estimate shelter along the wind. Reduce long-wave amplitude and spray inside a bay before changing short ripples. Bound horizontal travel at banks and keep the vertex and shading fields in phase. Drive one receding front from compression, depth and impact. Advect its broken foam along the current. Fade wet sand only where recent contact is known. For 12, use gravity-aligned fall detail and reserve mist for verified impacts.

**Optics.** Use the refracted path to the bed to attenuate red before green and blue in clear water. Increase scattering and shorten visibility near verified sediment. Use the bed’s actual brightness. Preserve the overhead viewing cone below water and keep sky out of a covered pool. For 25, gate the existing optional glow by warm shallow water, night and recent disturbance. Clear old trails when surface identity changes.

**Review.** Compare sand at 1, 4 and 12 blocks of optical path. Repeat under a pier, beside reeds, at the negative-coordinate seam and through the 21–30 block wave fade. At the same wind setting the protected surface should have lower long-wave variance. Check diving, stacked falls and a closed dam. Track W1, W2 and M2.

### Ice · Ice and snow

**Build on** the separate clear and dense ice IDs 103 and 106 and `ice.glsl`. Light a frosted cap with a broad lobe, reserve sharper reflections for exposed wet faces, and attenuate transmitted light along the supported path. Use an explicitly bounded approximation if a rear face is unavailable. Vary internal layers in world coordinates. A bright cyan seam needs a light source on the far side. Treat snow as a diffuse reflector with filtered grazing sparkle.

**Review.** Frame a bright exit through the tunnel in 09, then orbit the ice and water seam in 10. The arch should progress from white frost to cyan to navy. Cover the exit and the glow should subside. The water must stay independently reflective. Keep a trace of texture on sunlit snow at the same exposure. Track W2, M1 and M2.

### Dust · Dry air and distant light

**Build on** the existing short aerosol column, directional sky and cloud shadow. In 17–20 and 37, tie dust to low terrain and wind exposure, keep upper air clearer, and distinguish copper direct sun from cooler sky in shadow. Weight red bounce by an actual nearby rock donor. For a dry spell bias particles toward gusts and the lee of terrain only where shelter data is valid. Align fine sand relief with wind and fade it with pixel footprint. Terrain color and authored texture keep their own strata.

**Review.** Look through two arches, fly above a plateau and return at moonrise. The farther arch should lose local contrast first. A white build and the moon stay distinguishable beside red rock. Inspect a gray ramp in the purple canyon for banding before any grain. Match the far terrain haze to the visible sky. Track A1, L1, E1 and D1–D2.

### Weather · Storms and shelter

**Build on** `wind.glsl`, `rain.glsl`, `storm.glsl` and `impacts.glsl`. Share one moving weather field between cloud shadows, distant curtains, slant, impact ripples and spray. Vary wetting with sky exposure and porosity. Let ledges drain sooner than hollows. When precipitation type is unknown, preserve the game’s weather. Avoid producing a second rain layer or wetting a sheltered floor.

**Lightning study.** References 22 and 23 depict many accumulated paths. Preserve their branching, varied thickness and internally lit cloud cavities. Start with a static debug event. Only a verified event location may drive ground illumination. Share one event with water reflections and cloud lighting, and mask it behind terrain. Offer a no-flash option, keep rapid sequences out of gameplay and restrict any accumulation to an optional still.

**Review.** Walk from rain to a porch and back. The headland stays veiled through the opening. Ripples disappear under a solid roof. A sheltered lamp stays amber during the static storm test. Compare before, during and after rain with a locked meter. Track A2 and P1.

### Heat · Fire and the Nether

**Baseline.** `lava.glsl` separates moving lava and stationary magma. `light.glsl` has a Nether fill response. The Overworld volume cannot establish Nether occlusion. Treat a connected Nether light estimate as a dependency for local lit fog.

**Build.** In 05–08 use the dark charcoal surface as the dominant value. Heat opens narrow red fissures into orange or yellow cores. Preserve a continuous cool shell. Stretch channels down falls, vary exposed heat on lakes, and keep magma fractures anchored. Apply this only to valid materials. Add steam where a hot flow meets confirmed water in the Overworld. Use ash or rock dust for dry impacts. A projected neighborhood alone cannot prove contact.

**Local light.** Gate reflected spill and haze by source visibility. Prove one blocked pillar and two separated floors first. Until occupancy is trustworthy, keep the existing local surface and lightmap fallback. Separate amber shroomlights, blue soul flames and red lava under one exposure. Reserve flying droplets for located, depth-tested sources. Skip the effect when source position is unknown.

**Review.** Turn a corner at a basalt pillar. The lava can light the near face while the far room stays dark. Remove the source and inspect the first uncovered frame. Repeat at an Overworld lava pool, in a closed lush cave and beside soul fire. Track N1, M2 and T1.

### Orbit · Night skies and the End

**Baseline.** `void.glsl` already contains the gas body, rings, companions and deep sky. `moon.glsl`, `sky.glsl` and `accretion.glsl` cover separate celestial paths. Preserve the existing choice of rounded cubes or spheres and the quiet direction of the sky opposite the giant.

**Build in layers.** Use 26 and 28 for an uneven star population, a soft dust lane, dark cavities and a few silver knots. Use 27 and 31 for a thin illuminated limb that widens toward the sun. Use 29 and 30 for differently moving belts that wrap around one large oval storm. Add fine clouds only where the footprint resolves them. Give a smaller world sparse clustered lights on its night side, dimmed by cloud cover.

**Compose.** Use 32–36 for ring depth, thickness, gaps and quiet silhouettes. Integrate ring opacity over the pixel’s radial width. Apply mutual shadows from the same light direction. Respect ordering between background, companions, body, ring, local haze and terrain. Choose one dominant silhouette per view. Use cold rim light sparingly on exposed island edges. Keep planet directions and phase continuous across all five End biomes. Vary near air, surface response and shelter with each island region.

**Review.** Test ring crossings behind chorus branches, opposite orbital phases, both body shapes, minimum and maximum angular sizes, timer wrap and a rapid flight through several island regions. Look for stars through solid disks, flickering gaps, contour spikes and a planet popping on a boundary. Track E1–E2 and P2.

## Acceptance and cost

| Test | Measurement | Proposed gate |
| --- | --- | --- |
| Fixed pairs | Record camera, world, sun, weather, frame time, tier, resource pack, exposure, film and grid. Capture linear light and display color. | Compare current and candidate frames before grading. Repeat with auto exposure and the default profile. |
| Depth and color | Mark a shaded step, a mid-distance ridge and a far ridge. Include pale and dark neutral surfaces. | Retain local step detail. Reduce distant contrast progressively except where a measured bank or light break intervenes. |
| Boundaries | Log climate weights, optical depth, raw lighting, wetness and frame differences on a slow crossing. | No synchronized screen-wide tint jump, stale dimension history, visible seam or ghost on newly uncovered surfaces. |
| Motion | Repeat at rest, in a lateral pan and in flight. Test 8, 16, 256 and Smooth water grids. | No fixed shadow terraces, marching foam lines, crawling ring gaps or glints through solid objects. |
| Cost | Profile one feature at a time and all together. Compare 96 stationary draws after 24 warm-ups, then a separate moving trial. | Aim for at most 8% higher median GPU time and 10% higher p95 per matched High scene for the combined default changes. Reduce optional work first. |
| Compatibility | Link all tiers and dimensions. Repeat shoreline and horizon tests separately with vanilla distance, DH and a compatible Voxy setup. | No claim of distant compatibility until an actual shoreline crossing passes on that route. |

**Timing context.** The earlier High ocean sample on this RTX 3070 at 2560 × 1440 measured 7.542 ms median and 8.103 ms p95. Applying the proposed limits to that exact scene gives about 8.15 ms and 8.91 ms. The separate rainy inlet has its own control. Across two paired launches Preview 17 increased its mean of medians by 11.0% and mean p95 by 3.4%. The median misses the target. See the [test record](STATUS.md) for individual runs and limits.

**Handoff.** Profile the rain view with Biome Atmosphere off and on, then check the moving door and a natural climate boundary. For each subsequent change, save the reference numbers, camera settings, before and after frames, overhead, first failing frame and fallback. Record linked, offscreen and in-game results separately. The atlas and biome entries capture design intent. The build record remains the authority for what actually runs.

*AI-assisted art and engineering plan based on user-supplied images and this renderer’s source. No external texture or model is proposed for redistribution.*
