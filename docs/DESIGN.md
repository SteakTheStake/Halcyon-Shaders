# Halcyon Native • Renderer design and review guide

**Working build name — Tideglass.** The goal is a recognizably Minecraft landscape that feels quiet enough to inhabit, vivid enough to photograph, and consistent enough to trust in motion. Halcyon suggests calm. Make that calm come from the way light moves through the scene. Leave room for a violent storm or an enormous planet to feel extraordinary by comparison.

The [land and light guide](LAND.md) maps the material, vegetation, lighting, cave, climate, Nether, End and lens stages to their controls and tests. Preserve the same undeformed coordinates in the terrain and caster programs. Test the nearest colored pane in front of an opaque wall before changing the shadow buffers. Keep the held-light contribution independent of direct sun and before exposure. Test both hands and a thin intervening pillar. Preserve the shared phase between planetary motion and the island light.

Keep texture reconstruction local to the surface that needs it. Store generated terrain fields with their [reproducible source](FOUNDRY.md). Verify that all four tiles repeat independently, including derivatives and diagonal samples at the corners. Reconstruct pigment within one sprite and use a separate signal for its fine relief. Filter each frequency by projected size. Test orientation with vertical and horizontal logs, full bark and cut ends. Preserve a mapped material's normals, alpha and pigment. Verify any change to foliage coverage against the shadow caster at the same distance. Check the [terrain guide](LAND.md#reading-the-surface) before changing grid behavior.

Iris reads the optional feature list from the unprocessed properties. Declare tessellation there once. Gate the solid terrain sibling with the program condition so the ordinary path never pays for patch draws. Use the [mesh fixture](../tools/mesh_checks.py) to test both shared-edge views and compare the recovered receiver to the original face. Confirm that the meadow pipeline counter actually changes in the game. A successful standalone link cannot establish that Iris selected the stage.

This is a living design specification. [STATUS.md](STATUS.md) is the record of shipped code and tests. Everything described as a target, planned pass or future experiment is open work. [AGENTS.md](../AGENTS.md) is the short operating checklist.

## 1. What should survive every revision

**Start with a player on the bank.** The player can see pale gravel through a shallow current. The surface catches a broken line of sun, takes on green near reeds and turns ink blue over a drop. A bank of cloud passes and the same water cools into shadow. Walk beneath a ledge and the reflected sky gives way to dark stone. A lamp across the pool leaves one narrow gold streak. Each change has a visible cause. The pack should remain identifiable if the logo, resource pack and menu disappear.

| Scene | Preserve | Reject |
| --- | --- | --- |
| Clear noon | Neutral sand, green foliage with cool undersides, cyan along shallows, rich blue at depth | Cyan cast over stone, bleach-white sand, black leaf masses |
| Last light | Apricot light on west faces, lavender distance, bronze glints and a legible cold bank | Full-frame orange tint, a solid white horizon, crushed near shadows |
| Rain | Darker porous stone, reflective wet highlights, layers of receding headlands | Mirror grass, flat gray overlay, static vertical lines locked to the camera |
| Cave | Deep cool gray with recognizable ledges, warm local pools of light, colored reflection only near a source | Green and blue streaks on ordinary stone, luminous waterfalls, daylight mist in a closed tunnel |
| Ice | Glasslike clear patches, milky seams, layered turquoise shadows and a restrained grazing glint | An opaque blue wall, uniform alpha, cracks that swim with the camera |
| Nether | Separated dark reds, amber rim light and visible crust in hot lava | Monochrome red fog and white lava with no texture |
| End | Indigo space with breathing room, a large rounded gas giant, icy and amber belts, visible void below islands | Stars leaking through the planet, harsh outlines, clipped outer rings or unreadable bridges |

### Reference discipline

Use the user's screenshots as visual tests. The paired cave images from 17.26.33 and 17.26.35 ask whether water is identifiable. The 16.32.36 cliff checks haze. The 16.00.17 stepped waterfall checks light. The 02.27.34 and 02.27.37 marsh checks both high and low camera angles. The 18.05.38 underwater, 18.27.20 ice, 18.29.28 lake, 18.35.23 storm and 18.37 lava views define further targets. Record a short visual description if files are unavailable. Do not package these references.

Design from appearance and behavior. Never consult another shader's implementation for a shortcut. All algorithms, pass layouts, defaults, UI copy, code and future assets must have a traceable origin. If an idea requires a texture, first try generating the physical field in this project. For any approved external asset, retain source, author, date, rights, modifications, source hash and intended destinations. Keep a record of AI assistance. Keep the previous project's identity and distribution decisions separate from this tree.

## 2. Renderer contract

Target Minecraft Java 1.21.11 with Iris in MintRay-Lab first. Additional loaders and game builds need separate verification. Use GLSL 330 compatibility for the pack. The optional standalone study uses core OpenGL with a small output adapter. A Python build expands a shared program library into explicit programs for the three vanilla dimensions. Generated files are disposable.

| Stage | Reads | Writes | Responsibility |
| --- | --- | --- | --- |
| Overworld shadow | Geometry and cutout alpha | Shadow depth | Occlusion from the current celestial light. Keep caster and receiver transforms paired. |
| Opaque gbuffers | Atlas, tint, block material, normal, light levels, shadow | Linear HDR scene in `colortex0`, opaque material in `colortex5` and engine depth | Preserve cutout silhouettes. Resolve material response, ambient occlusion, sky and lamps once. |
| DH terrain, experimental | DH material IDs, tint, normal and light | Linear color in 3 and separate DH depth | Compare reconstructed view positions during resolve. Water compares against vanilla opaque depth. |
| Optional Overworld deferred | Direct light and depth | Contact visibility and depth in 7 | Trace short screen-space shadows. |
| Optional Overworld deferred 1 and 2 | Opaque HDR, surface tags, depth and reprojected path history | Quarter-size bounds in 11, half-size moments and color in 12 and 13, optional reservoir in 14 | Reject changed surfaces and resample the indirect term. Read [transport notes](TRANSPORT.md) before changing the packing. |
| Overworld deferred 3 to 5, trace mode 4 | Half-resolution paths, surfaces and variance | Half-resolution filtered lighting and variance in 1 | Filter with 1, 2 and 4 pixel spacing. Preserve raw history. |
| Deferred resolve (Overworld deferred 6, otherwise deferred) | `colortex0`, opaque `depthtex1`, `colortex5` | `colortex0` and `colortex4` | Estimate local indirect light. Fill empty sky pixels. Freeze the complete opaque scene including sky for later reads. |
| Translucent gbuffers | `colortex4` and `depthtex1`, local light, biome color | `colortex0`, engine-managed depth | Refract the verified bed, resolve Fresnel and reflections. The resolved water and ice already include the background. |
| Composite | Linear scene mip chain and nearest `depthtex0` | Linear HDR scene | Scatter light from highlights across three scales. Integrate air or water to the nearest visible point before filtering coverage. |
| Optional composite 1 and 2 | Scene color and depth, previous transforms, frame time | Pixel meter in 10, HDR history in 15 and rewritten scene | Exposure adaptation and either temporal smoothing or a timed shutter. The shutter uses 32-bit floats to preserve elapsed time. |
| Final | `colortex0` and nearest `depthtex0` | Display RGB | Estimate coverage at stepped silhouettes in fogged HDR. Apply exposure, stock, shoulder, gamma and grain. Keep the HUD independent. |

**Lighting and diagnostic outputs.** The contact path keeps opaque direct light in 6 and contact coverage plus linear view depth in 7. Its four-tap resolve rejects off-plane neighbors. When the separated key is available, remove screen-space AO from the direct term before applying contact. Optional material reflections use 8 for world normal and roughness, and 9 for Fresnel color and sky access. Adaptive exposure uses a separate 1×1 history in 10. Diagnostic views 5 through 16 read the frozen opaque result in 4, so weather, water, glow and film cannot modify the displayed signal. Only the four HDR views apply a fixed square-root shoulder. Direct light here includes the material response and cloud visibility. Shadow Map Visibility is the filtered geometric result before cloud modulation. Direct Sun and Moon precedes contact. Block Lighting includes any enabled flood contribution.

**Why attachment 4 matters.** Iris reserves samplers 0 through 3 in gbuffers for other inputs. A valid GLSL link can still display an atlas in the water. Keep the opaque snapshot in attachment 4. The second output of `RENDERTARGETS: 0,4` is `gl_FragData[1]`. The output slot is the position in the list. Never read the accumulating translucent target as its own source. Retain a tested answer for overlapping glass, ice, particles and water before calling transparency complete.

**Opaque material attachment.** The second geometry output goes to the default RGBA8 buffer at index 5. It clears to four explicit zeros on every frame. RGB carries the square root of linear albedo. Alpha encodes the dominant geometric normal in the order +X, -X, +Y, -Y, +Z, -Z using 1/6 through 6/6. A wet top face can add up to 0.073 to the +Y code for a short-range reflected layer. Round to the nearest axis before normal use. Values below 0.08 identify non-receivers. Zero with RGB emission encodes a molten source, 0.04 labels a light donor and 0.065 marks Voxy geometry. Emissive surfaces can send radiance, even if they skip reception. The deferred pass consumes this attachment before any transparent geometry. Write it alongside the scene when adding new opaque paths. Keep translucent output on 0 alone. Test that the local exchange leaves a uniform flat wall unchanged, shades an inside corner and picks up red light next to a red source.

**Coordinates.** One world unit equals one block. Track position as camera-relative until evaluating a world-space effect. Transform points with translation, rays and normals with the rotational part only. Water input `pos` is camera-relative in world axes. The reflection march operates in view space with negative forward Z. Reconstruct opaque depth with the inverse projection at the center of the exact pixel being sampled. Reject invalid or foreground pixels and use the unshifted pixel. Treat a sky miss explicitly. Do not rely on the last attempted reflection sample being valid.

**Color.** Atlas and tint enter through `hnLinear`. Use the piecewise sRGB transfer function in both directions. Do all lighting, transmission and mixing in linear RGB. Preserve values above one until the display stage. Guard normalization, divisions, power bases and zero-width ramps. A real bright source should survive the film shoulder with some hue. Do not encode scene data in spare channels without documenting its units, precision, clear behavior and lifetime.

**Scale.** Snap surface effects using `hnEffectPos`, before wave, foam and future splash evaluation. Derive the footprint from continuous positions. Keep geometry, edges, bed tests, depth, fog and the HUD continuous. The grid also drives ice inclusions, wet patches, rain rings and caustics. Test grazing angles and negative coordinates. Lava flow remains a future extension. Large world-coordinate precision and timer wrap need separate motion tests. A screen mosaic is never a substitute for anchored material detail.

**Materials.** Maintain one registry in `shaders/block.properties`. The initial assignments are 101 water and bubble columns, 102 lava and magma, 103 ordinary and frosted ice, 104 selected emitters 105 thin foliage, 106 packed and blue ice, 107 polished metal blocks and 108 soul flame fixtures. Unknown IDs follow the ordinary diffuse path. Verify RGB, AO and lightmap independently in each dimension. Check the actual render layer before giving opaque packed or blue ice a transmission path.

Useful API references are the Iris documentation for [gbuffers](https://shaders.properties/current/reference/programs/gbuffers/), [color attachments](https://shaders.properties/current/reference/buffers/colortex/), [depth snapshots](https://shaders.properties/current/reference/buffers/depthtex/), [output routing](https://shaders.properties/current/reference/constants/rendertargets/) and [feature switches](https://shaders.properties/current/reference/shadersproperties/features/). Confirm behavior against the installed version before relying on a new feature.

## 3. Make each system earn its place

### Water and shores

1. Establish the opaque bed and the normal of the real surface. Measure travel through the medium in blocks. A foreground reed crossing the water cannot become the bed behind it.
2. Keep attenuation wavelength dependent. Red falls first, deeper blues last. Use the supplied water color as a continuous input. A marsh should shift toward tea green without looking like a dyed plane. A shaded stream should retain enough contrast to see a liquid surface over light sand.
3. Separate wind swell, shorter ripples, downward flow on walls and contact disturbance. Refine the first split between sheltered cave pools, shallow marshes and open ocean using light exposure, depth and local slope. Green vertex tint is currently a proxy for marsh water. Blend continuously. Prevent an abrupt change when the player crosses a biome boundary.
4. Fresnel sets the angle response. Screen reflections carry a confidence value. Fade toward the environment on misses, near edges and in low-confidence depth discontinuities. Fade sky visibility with occlusion. Never brighten the full waterfall to rescue a few glints.
5. Feed contact foam, falling spray and droplets with the same local light and selected grid. Break up long contours. Plain square white outlines around lily pads are a regression. Add motion and foam from local flow only when that input is credible.
6. Underwater, test the view through the critical cone, fog continuity on crossing the surface, deep darkness and torch response. The terrain path now projects light onto sunlit surfaces below the submerged camera even if the waterline is offscreen. Test the transition on rising toward a bank and avoid lighting dry terrain above the waterline. Reserve night bioluminescence for disturbance, with independent strength and a true off state.

**Open water.** Parameterize the surface in undisturbed block coordinates. Four wave groups with a shared time base carry the long silhouette, and a second harmonic narrows the peaks. Evaluate the true gradient through the horizontal orbit before adding short bands. Block vertices use the same corner test from every adjacent quad. Geometry fades from 21 to 30 blocks horizontally and 10 to 13 vertically. The shading continues across that boundary. Test both wet and dry eye states at a wave crossing. A texture grid must never quantize the geometry.

**Lighting and spray.** Deep troughs receive less fill. Backlit peaks transmit green, with less saturated patches where bubbles collect. A narrow warped film and fine bubbles trace the breaking regions. In ordinary Overworld rendering, after opaque lighting finishes, the water draw reuses colortex5 for the spray strength and a marker. Only marked surfaces in front of their opaque bed seed the low-angle screen effect. Keep this path off during diagnostics. The effect depends on visible crests and has no particle history. The foam pattern responds to current conditions and has no stored wake.

For open swell, `hnSeaCompression` measures how neighbouring horizontal displacements converge. The negative trace of the displacement gradient divided by swell gain gives a cue for a steepening lip. Blend it with height for foam and jade scattering, keeping the wave geometry unchanged. A wide, high shoulder should show less foam than a compressed front. `hnGlitterWidth` narrows the reflection of the sun only where the surface grid and pixel footprint still resolve capillary waves. Run `tools/crest_checks.py` and compare the default grid and Smooth from the same camera.

### Lighting, weather and materials

**Biome atmosphere.** Keep `HN_BIOME_AIR` on by default and independent of quality. The six Iris inputs in `shaders.properties` follow the camera biome and ease independently. Use named IDs because several very different coasts share temperature and rainfall values. An unknown biome, missing inputs or a neutral profile adds no bank. A distant hill shares local air even when its ground belongs to another biome. Never use a camera transition to repaint every water surface.

For a level ray inside a layer, the ratio of clipped to total length must approach one. Add the same small value to both lengths and let the parabolic profile vanish at the edge. Wind offsets the centers by at most 0.435 radii. Stop only when a ray has passed both layers in its direction of travel, allowing 1.436 radii from each center. Check the bound again if the drift changes.

Clouds, mist and ripples use the same lattice noise. Fold each axis at the two cell edges once, then interpolate the four corner hashes. On water, skip the sky when the combined reflection weight reaches one or the sky contributes zero. For partial hits, preserve the environment, local probe and screen trace blend order. Use the [frozen storm comparison](PLAYTEST.md#atmosphere-performance) to separate arithmetic changes from moving weather.

Start each weather ray at its own continuous world position. Direct sky and terrain start at the camera. Reflected sky starts at the water hit, including its horizontal coordinates, in both the main and distant passes. Keep wave detail snapping separate from that origin. Hold the hit, time and reflected direction steady in the GPU test and translate the eye. The reflected bank depth, rain curtain, deck and sky must stay fixed. Fresnel and the path through air back to the eye can still change.

Integrate a low bank and an upper layer with the same wind field that moves the clouds. In `lib/climate.glsl` each clipped parabolic layer has an analytic mean along a ray. Fixed intervals ending at 36, 101 and 230 blocks keep earlier samples in place as the hit distance changes. Fade in between 4 and 24 blocks, reduce the contribution under cover and skip the added air on immersed views. Check clouds, their shadows and the reflected horizon together. Use local water tint for the reef, cold and sediment responses. Keep a neutral fallback for unrecognized colors. See the [climate comparison](PLAYTEST.md#climate-comparison) for the two diagnostic views.

**Lighting model.** In `math.glsl`, incident light is scaled to white diffuse response, with the factor of pi absorbed into that normalization. Axial direct sunlight is about 1.75 scene units at noon. A finite slant column attenuates the short wavelengths first near the horizon. Sky, land, water and clouds share that key and a separate diffuse sky term. The night source is artistically raised for gameplay. Block-light levels feed an approximate finite-radius attenuation curve. They encode neither emitter position nor spectral color. Do not describe this as calibrated radiometry or full path tracing.

- `light.glsl` uses a GGX microfacet distribution, correlated Smith masking and angle-dependent Fresnel. Compare a backlit leaf against stone. Check dry, wet, metal, ice and luminous blocks at the same exposure. Roughness is inferred from the material class and wetness. The resource pack provides surface color.
- `indirect.glsl` samples a bounded spiral of visible neighbors in view space. Nearby geometry blocks part of the fill. Neighbor radiance, face orientation, distance and receiver albedo determine the one-bounce estimate. This misses occluded and offscreen donors. Check moving occluders and camera cuts for missing light and halos.
- `shadow.glsl` estimates the blocker-to-receiver gap in blocks and multiplies it by the angular radius of the sun or moon. The image stays sharp at contact. The penumbra widens smoothly up to the filter's support. Medium, High and Max integrate a parabolic filter at subtexel offsets and pair neighboring weights for hardware comparison. Medium uses 5 depth reads and 4 paired taps over 4×4 texels. High uses 9 reads and 9 taps over 6×6. Max uses 25 reads and 36 paired taps over 12×12. Stained glass can add a color read and a second comparison per tap. Without separate hardware samplers the filter uses a fixed width. Potato retains the single comparison path. Limit each comparison to the nearest depth on the receiver plane. Run `tools/shadow_checks.py` for diagonal motion, source size and sloped surfaces. Check thin posts and canopy shadows in motion in the client.
- `shafts.glsl` measures sun access between camera and surface inside the shadow volume. `environment.glsl` integrates an exponential height layer and separates near haze from the distant sky. Confirm cave darkness and tree shafts independently. The synthetic coastline has no client shadow camera and assumes an open beam for this integral.
- `water.glsl` solves both dielectric polarizations at index 1.333 and reprojects a refracted ray onto the estimated local bed. Keep the checks against foreground donors. The normal-incidence reflection fraction should be near 0.02037. Underwater rays beyond about 48.6 degrees from the normal should have no direct transmission.
- `lens.frag.glsl` redistributes hot highlights across mip levels in scene space. `print.glsl` limits automatic adaptation to a small exposure window before applying the stock, shoulder and display transfer. Keep the glow at zero when measuring point responses.

**Preview 04 motion and material checks**

- `reflection.glsl` compares the accepted crossing with the final interval in view depth. It checks all four source depths for a filtered color and reduces confidence as valid coverage falls. Test a bright foreground strip against a dark distant surface. A screen-space ray can still miss the object between steps or near the viewport edge.
- `water.glsl` limits the projected slope when a glancing reflection would re-enter the bed. Test just above the interface and from below. In `impacts.glsl`, two damped fields of radial slopes perturb surfaces exposed to rain. Check cell boundaries, negative world coordinates and the selected grid. The rings infer exposure from the lightmap and do not track individual sprites.
- `ice.glsl` estimates the exit from a parallel slab, using an index of 1.31 and a thickness bounded by one block and the available opaque gap. Crossed seams and trapped air change scattering. Three samples at Potato and Medium and five from High upward test the depth of every candidate. This model cannot track multiple refractive layers or reconstruct a hidden exit face. Packed and blue ice are solid.
- `hnGlacier` in `relief.glsl` shades solid Overworld ice (106) when Procedural Terrain Relief is on. A projection shared across blocks varies the apparent absorption length, frost and fractures. Cap frost raises roughness, dense faces return cyan light and fine slopes fade with the pixel footprint. The directional scattering term estimates backlighting without sampling the background. Whiteworld and authored LabPBR surfaces bypass this treatment. Compare the same ice wall after translating the camera and check cap roughness against the side face.
- `edges.glsl` measures depth curvature in screen space. A continuous plane has affine projected depth and receives no filtering. A crossing uses its four diagonal neighbors to estimate staircase coverage. Compress very bright emitters in the weights to contain their footprint. Do this after the atmosphere and before film. Do not smooth the HUD or add a history dependency.
- The [Iris particle program](https://shaders.properties/current/reference/programs/gbuffers/) gives splash droplets a short near fade and local light. Prefer [particle IDs](https://shaders.properties/current/reference/miscellaneous/particle_properties/) where the support macro is present. On the 1.10.6 lab build `splash.glsl` tests the three exact opaque texel colors of the four stock splash sprites before tinting. Validate against the active particle palette when updating Minecraft. Never infer splash identity from the final tinted color. Switch off Splash Lighting for custom art that reuses these exact values. The pack contains no sprite files.

Consult the Iris references for [hardware shadow comparisons](https://shaders.properties/current/reference/buffers/shadowtex/) and [buffer lifetime](https://shaders.properties/current/reference/buffers/colortex/) before changing the sampling contract.


Keep direct light, sky fill, block light and emitted radiance separable in diagnostics. Establish a readable unlit cave before adding bounce. A shadow suppresses direct irradiance, highlights and directly lit spray together. Protect leaf silhouettes and gaps between fence posts. Check sub-block contact and distant shadow fade with the sun at a low angle.

Cloud coverage, color, edge light and water reflections should agree about storm intensity and the sun. Build distant rain curtains from a slowly advected cloud field with a finite base and a visibility integral. Keep near rain streaks independent. Test with the camera under a roof. Add local wetness only after sky exposure and drainage have believable inputs. Future fog shafts should respect solid occluders and fade at the same distance as terrain.

Develop advanced ice in two stages. First establish depth-safe, softly blurred transmission on translucent ice. Then add world-anchored fracture layers, trapped bubbles, roughness, edge scattering and a thicker scattering response for packed and blue ice. Preserve the player's resource pack. Avoid reading a hidden surface that the GPU never rendered. For lava, separate freely flowing channels from slow crust. Tone-map hot regions without erasing their structure. Do not make ordinary stone emissive by color threshold alone.

- Snow, snow blocks and powder snow (114) use `hnSnow` for a wind crust and fine roughness variation. Grains fade as their projected size shrinks. The light and eye directions determine which facets catch the sun. `hnStrata` projects a sloping bed across steps of rock (110) and sediment (111), reducing the contrast in sediment. These changes use the same Overworld, relief and material checks as the glacier. Look for pale seams that branch across the ice and stop short of turning the entire side white.

### The sky and the End

`hnLateSun` in `math.glsl` warms the key and reflected sky at low sun angles. Keep the broader direct light ramp through sunrise and sunset. Compare the sunward horizon with the opposite view in clear weather and rain. The sky pass estimates how much of a cloud lobe faces the light by comparing its density field with a sample along the light direction. The thin upper veil moves with the same weather system, behind the lower deck. Direct views and water reflections share the broad structure. Keep finer erosion out of the cheaper reflected march. Recheck horizon continuity after changing either light source.

Keep the sun and moon compact and visible behind thin cloud. Default to softened squares in the Overworld and a rounded cube with concentric rounded-square rings in the End. Preserve a round option. Use a continuous celestial frame across the day and test the horizon crossing. Future phases should follow the game cycle and soften the terminator. No baked rectangle around an object.

The gas giant has a fixed silhouette and an independent drifting field of storms. Detail should be strongest within the cloud banks and broad across the polar face. Fade the limb into the surrounding dust. The same ring radius and tilt must determine front versus back, the planet's shadow on the rings and the rings' shadow on the planet. Recheck the narrow gaps when zooming and rotating. Check vertical and horizontal FOV limits with every bevel extreme.

Preview 11 places a procedural Overworld, satellite, distant sun and comet behind the giant. Check the opt-in cloud lightning in motion and compare the horizon with nearby island haze. For a black hole, first bend a diagnostic background grid with a smooth radial deflection field. Then integrate the disk and near-black silhouette with the same projection. Test circular symmetry and rounded cube continuity independently. Reject axial spikes, a pinched pole or a discontinuous star field. Flash effects must be optional, local and restrained.

**Sky, rain and reflected light.** Keep the sun and the direction opposite it in world space. A bow needs lit rain between the camera and the surface. Evaluate the projected cloud opening once for the visible portion of the rain, inside the mixed-weather branch. Use global weather to distinguish shelter from a break in the storm. Preserve the same geometry on reflected rays. In the cloud march, filter high frequencies by the spacing between samples. Add fine erosion once at a representative height on visible cloud shoulders.

Anchor the stellar field to the celestial clock. Use the illuminated lunar fraction for the halo and the contrast near the moon. Preserve broad light and extinction in reflections. Omit individual star points there. Where the shoreline emits light, follow the displaced water and require disturbance, darkness and sky exposure. Fade individual cells before the larger wash of light.

### Photography

Exposure and tone mapping remain active when film is off. Film controls stock, focus blur, glow and display-space grain. The adaptive meter uses a separate 1x1 target. Keep the meter fixed for image comparisons. In Daylight and Tungsten, warm halation needs red energy in the bright source and contrast on the dark side. Test saturated blue, neutral gray, a warm lamp and a hard sun edge. Keep the wide veil neutral.

Temporal smoothing clips reprojected HDR history to the local neighborhood and rejects depth changes. Long exposure takes priority. It integrates linear light by elapsed time, clips the last interval to the remaining duration and holds the completed image. Moving the camera or changing the lens restarts the shutter. At 2560x1440 a pair of full-size targets in 15 costs about 56.3 MiB for smoothing (RGBA16F) or 112.5 MiB for the shutter (RGBA32F). Check resets across resizing, reloads and dimensions in Iris.

Diagnostics 17 and 18 run the normal scene through temporal resolve. View 17 encodes horizontal and vertical camera displacement in red and green. Gray is stationary and each channel saturates at 16 pixels in either direction. Sky motion uses rotation alone. There are no object vectors. View 18 shows the actual previous-frame blend weight. Black means no reuse, white means a held exposure. Motion remains available even with both history modes off.

**Light Trails.** This optional film response uses the same shutter clock and history allocation. For color C with linear luminance L, store the running time average of C × max(1, L / 0.055)². On display, multiply this average by max(1, its luminance / 0.055) raised to −2/3. A steady input decodes to itself. A brief bright source over black leaves more energy in its path. The complete shutter bypasses temporal smoothing. Without film the shutter stays linear. Diagnostic 20 must read the incoming extinction even while a photograph is held.

## 4. A frame budget with a way to test it

These are **engineering targets**, with no benchmark claims. First reference computer is the local RTX 3070. Use 2560×1440 native, 16 chunks, default game textures, the same simulation distance, no frame cap, no VSync and no distant terrain extensions. Record CPU, driver, Java, game and mod versions before the run. Repeat at 1920×1080 for scale and on integrated graphics before making a low-end claim.

| Profile | Shadow map / range | Shadow taps | Cloud samples | Wave bands | Reflection steps | Indirect samples | Air samples | Initial median GPU target |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Max, Vanilla Ultra default | 10240 / 192 | 36 | 24 | 8 | 48 | 40 | 32 | ≤ 33.3 ms |
| High | 4096 / 128 | 9 | 9 | 5 | 16 | 14 | 10 | ≤ 12.5 ms |
| Medium | 2048 / 96 | 5 | 6 | 3 | 10 | 8 | 6 | ≤ 10.0 ms |
| Potato | 512 / 48 | 1 | 2 | 1 | 0 | 0 | 0 | ≤ 6.9 ms |

Use the exact rows in `shaders.properties` for client trials. Every profile assigns the same set of options, including pass switches. This prevents expensive Max passes from persisting in Potato after a preset change. Keep strength controls independent of sample counts. The shell of the gas giant and the Nether haze also use these budgets. For tests spanning the four profiles, see [Playtest](PLAYTEST.md#quality-presets).

Preview 31 uses Max and Vanilla Ultra together for new installs. The style slider selects a material sampling rule and scene-linear color response. It never silently overrides a cheaper quality tier. Vanilla Ultra caps dense terrain maps and surface effects at 16 samples per block axis. It preserves the original derivatives for mip choice. Displacement, grass and branch shapes and specular response are evaluated at their geometric or screen resolution. The other three looks allow finer surface grids and native pack resolution. LabPBR is enabled by default. Neutral maps still use the generated finish on eligible vanilla tiles.

The End uses [six separate ImageGen maps](ORBIT_TEXTURES.md) in the sky resolve pass. Map longitude repeats with a narrow overlap at the seam. Cloud winds make whole revolutions over the Iris clock period. The gas giant combines atmospheric opacity and the cloud shadow along different paths. The satellite pair uses the shared moon materials at two apparent sizes.

The settings file is authoritative for actual work. Change profile numbers only after a measured tradeoff. Preserve the user-selected grid, silhouette, bevel, film, exposure, wave strength and clarity. Lower tiers can soften detail and shorten tracing distances. A sudden change from lagoon blue to gray or the disappearance of clouds fails.

1. Load a prepared offline route. Warm chunks and GPU for 30 seconds. Record a fixed 60 second path three times per build. Pair a still view with a moving path. Compare against both a shaders-off run and the last accepted Native build. Avoid mixing world generation, shader reload and steady play.
2. Record median, p95 and p99 frame time, worst repeated spike, GPU utilization, VRAM, resolution and capture method. A frame counter alone cannot isolate GPU cost. If GPU timestamps are unavailable, label wall-clock measurements as end-to-end. Keep CPU bottlenecks visible.
3. Start High with provisional shares of 3.0 ms for base geometry and shadows, 2.0 ms for cloud and sky, 3.0 ms for water and other translucency, 1.0 ms for final display, and 3.5 ms for game work and margin. Reallocate from measured captures. Measure the ocean, tree canopy and cloud-heavy views separately. Avoid spending the unused budget of one scene in every scene.
4. Investigate any repeatable median regression above 5%, a p95 above 1.35× the target in GPU-bound runs, rising memory across five reloads or an inverted tier ordering. Use isolated pass timings and one variable at a time. Measure before adding temporal caches, larger attachments or more texture fetches.
5. A 2560×1440 RGBA16F image costs 28.125 MiB per physical copy. Include both sides of a flipped pair and all shadow, depth and history allocations in the estimate. Confirm allocation with a GPU capture. Avoid another full-resolution copy unless it saves measured work or solves a visible artifact.

## 5. Acceptance route

Keep a small set of reproducible, user-approved test worlds. For each entry store seed or a private save identifier, world version, dimension, coordinates, yaw, pitch, FOV, weather and time. Use the same route and tick conditions for paired captures. Save full-resolution PNGs and short clips outside the runtime pack. Keep a copy with UI shown for gameplay checks. Mark real captures and synthetic renders distinctly.

| ID | Setup and action | Required observation |
| --- | --- | --- |
| A | Clear river at noon, look down and then along the surface. Put gravel at 1, 3 and 8 blocks of depth. | Shallows read as water from both angles. Contrast falls progressively. A reed in front stays intact. |
| B | Marsh at low sun, lily pads on the waterline. Strafe between negative and positive coordinates. | Continuous tint and anchored ripples. No dry patches, hard white perimeter or sawtooth jump at the origin. |
| C | Shallow cave pool beside lava, then close the skylight. Cross the waterline twice. | Cool identifiable liquid near warm light. No portal of sky, fluorescent rock or duplicate fog. |
| D | Stepped waterfall half in direct sun, half under a broad overhang. Back away until fog hides the cliff. | Shade suppresses the water highlight. Water and stone recede together. No bright triangular facets. |
| E | Swim below a shelf, turn toward the sky and look sideways into depth. | Stable critical cone and underwater color. Sunlit beds below the eye retain caustics while the waterline is offscreen. Shaded rock stays quiet. |
| F | Ice tunnel facing snow and direct sun. Put glass and a moving entity behind thin ice. | No atlas contamination, black seam or foreground refraction. Confirm which layers actually transmit. |
| G | Day, sunset, night and downpour from the same shore. Pan under leaves and walk behind a fence. | Sky, reflected light and cloud direction agree. No lighting pop, thin-block leaks or edge sparkle. |
| H | Nether lava, soul fire, dark basalt and a portal. Equip an enchanted item. | Textured heat, distinct cold emitters, stable portal and visible hand. |
| I | End facing west toward the north, about 27° above horizontal. Zoom, rotate and cross an island silhouette. | Rings occlude correctly, stars stay behind the planet, islands hide the entire sky. Repeat with round and cube. |
| J | Equip an item, break a block, move through particles, use night vision and blindness. Reload and change dimension. | Gameplay cues survive. No extra sky drawn over geometry, stale history, lost alpha or persistent flashing. |

Review stills at fit-to-screen for composition and at 100% for edge behavior. Review a slow pan, a sprint and a stop. A still cannot demonstrate stable reflections. Compare shaded vs lit samples of the same face and compare adjacent water and land at equal fog distances. Investigate individual saturated channels in dark neutral rock before adjusting global exposure. For the grid, test Smooth, 8, 16 and 256 on the same surface. Only the surface features should change scale.

### Failure triage

| Symptom | Inspect in this order |
| --- | --- |
| Atlas or black squares in transparent blocks | Pass order, snapshot attachment, target list, sampler binding, then depth |
| Dry-looking pool | ID 101, normal orientation, bed distance, transmitted color, Fresnel confidence, then light |
| Luminous waterfall | Skylight, direct visibility, wall classification, reflection fallback, foam radiance |
| Swimming surface | World origin and camera fraction, grid calculation, derivative footprint, temporal jitter |
| Bright cave | Raw texture, material ID, block and sky levels, AO, fog source, night vision, final exposure |
| Flashing edges or speckle | Invalid powers or normalization, shadow bias, rejected refraction tap, last valid reflection hit |
| Ring behind the wrong face | Sky basis, view vector, tangent-plane orientation, local ring radius, coverage |

## 6. Build and verification protocol

Use Python 3.10 or newer from the project root. The pack builder needs the Python standard library only. Building never reads shader files from another project.

```powershell
python -B tools/check.py
python -B build.py
```

The unpacked, generated source lives under `out/preview/shaders`. The installable archive is `out/Halcyon-Native.zip`. Use the optional lab install after validation. The installer backs up an older Native archive under `out/previous`, compares bytes and never edits Iris preferences.

```powershell
$lab = Join-Path $env:APPDATA 'PrismLauncher/instances/MintRay-Lab/minecraft'
python -B build.py --install (Join-Path $lab 'shaderpacks')
```

For the optional GPU studies use a separate development environment with NumPy, Pillow and ModernGL. These are development dependencies only. They never enter the shader ZIP.

```powershell
python -m pip install --target out/qa-deps moderngl numpy Pillow
python -B tools/lighting_checks.py
python -B tools/optics_checks.py
python -B tools/ice_checks.py
python -B tools/reflection_checks.py
python -B tools/study.py --width 1600
python -B tools/study.py --width 1600 --scene orbit --round
python -B tools/study.py --width 2560 --scene storm --timings
```

The study draws a procedurally generated test coastline or an unobstructed End sky. The artificial receiver uses a separate voxel traversal, simple textures, analytic water geometry and controlled lighting. It exercises production sky, water, air, shading and display functions. It cannot validate the Minecraft renderer, material routing, shadow bindings or gameplay performance. Keep its outputs clearly labeled.

The `--timings` mode does two sweeps in opposite order across High, no silhouette smoothing and no indirect. The camera and input clock stay fixed. Each synthetic pass receives 24 warm-ups and 96 measured draws. These figures exclude the Minecraft engine and the test fixture's geometry generation. A later pass can receive a changed input from an earlier pass. Use the cost of the pass that owns the option for comparisons. Repeat when the GPU is idle before drawing conclusions.

**Compiler matrix.** Validate includes, settings metadata, all source branches and program links with the installed target Iris parser and graphics driver where available. Include defaults, all four profiles, Smooth plus round, 256 plus maximum bevel, zero wind, zero grain, both exposure limits and all four film stocks. Check all dimensions. Record parser build, GPU, driver, shader tree hash and whether sources were transformed. Rebuild after any source edit. Treat a stale preview as a failed test.

**Runtime matrix.** Run the [isolated Fabric test](PLAYTEST.md) first for real screenshots, per-dimension pipeline checks and stationary GPU timing. Keep client tests separate from player worlds. In an approved Lab session select Native, inspect the Iris log, reload twice, change profile, resize, change dimension and restore the previous selection when appropriate. Check settings persistence. Verify the grouped controls and non-English fallback. Perform scenes A through J. Test at least one other GPU family before broad compatibility claims. Store evidence under `out` or in a private review directory. Never ship private logs.

## 7. Long-term review sequence

Use the [active roadmap](ROADMAP.md) for current task order and [STATUS.md](STATUS.md) for verified results.

1. **Prove the frame.** Finish the independent three-dimension pipeline and confirm a full Iris launch. Verify material mapping and depth ownership, cutouts, shadows, hands, particles, GUI and block breaking. Obtain the first actual frame-time baseline. Fix any missing geometry before adding new effects.
2. **Prove the shoreline.** Close scenes A through E. Add scene-specific flow, soft, grid-aware splashes and underwater light receivers. Compare moving views. Make a one-block cave pool immediately identifiable while preserving visibility through it.
3. **Prove the materials.** Finish ice, hot lava, tinted lamps, cave adaptation and wetness. Extend the effect grid. Bring opaque and translucent behavior into agreement under all three dimension lights. Introduce optional material maps only with a tested vanilla fallback.
4. **Prove the weather and sky.** Tune motion, phases, horizon continuity and rain curtains. Finish celestial layering, satellite and comets. Gate lensing, ocean glow and lightning behind reliable settings and performance checks.
5. **Prove the camera.** Finish the photography controls, film bypass, subtle bloom and long exposure. Check camera cuts, resize, shutter timing, motion and reset behavior. Validate the neutral view again.
6. **Prove the release.** Repeat the full scene, device, settings and performance matrix. Verify provenance and archive contents from a fresh source export. Document supported versions, known limitations and rollback. Use only genuine game captures as gameplay examples. Publish only with explicit authorization.

### Required handoff at the end of each session

Record the visible problem, changed files, exact build, tests and hardware, what was actually observed, any performance delta, what is still untested and the next highest-value action. Avoid ranking the shader against other projects without controlled comparisons. Preserve the best frame and the worst failure from each review. The latter decides the next experiment.
