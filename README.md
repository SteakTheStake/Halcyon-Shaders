# Halcyon Native

**Development Preview 31** · [Rendering roadmap](docs/ROADMAP.md) · [Build evidence](docs/STATUS.md)

An independent Minecraft Java shader for Iris. Look for the contrast between cool river shallows and warm light, a softer horizon in rain and the ringed gas giant in the End.

## Preview 31

**Vanilla Ultra** with **Max** quality is the new default for a clean installation. Existing Iris overrides still apply. On the first settings page, choose quality for GPU cost and **Style** for the look. Max is demanding. Try High or Medium first on a memory-limited system. The four quality budgets are listed below.

- **Vanilla Ultra** pairs a 16×16 terrain material grid with LabPBR, procedural materials, displaced surfaces and waves. A finer water grid or Smooth is capped at 16×16 in this style. The cap applies to map sampling. Geometry, plant cutouts, individual nails and lighting still resolve between texels.
- **Natural** opens the grid and uses a restrained neutral palette. **Nocturne** cools and deepens shadows. **Golden Hour** warms highlights. The photography controls work with each style.
- Look for individual stones, moss in joints, board seams and iron nailheads. Walk under a sideways log and follow its bark around the bottom. At ground level, compare petal light with rougher grass and forked branches within nearby leaves.
- In the End, the gas giant and ocean world have independent weather maps. The moon uses separate mineral and crater relief maps. Sky detail stays independent of the terrain grid.

## Preview 30

High was the default in Preview 30. The four profiles set the same rendering options in both directions. They preserve the camera, color treatment, resource pack selection, LabPBR switch, water clarity, wind, grid and celestial shape. Choosing a preset also restores the standard spiral indirect light mode. Select experimental diffuse rays separately afterwards.

| Profile | Shadows · pixels / blocks | Filter | Shafts | Clouds | Indirect | Reflection steps | Waves | Terrain |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Potato | 512 / 48 | 1 | Off | 2 | Off | Sky only | 1 | Stock surfaces |
| Medium | 2048 / 96 | 5 | 6 | 6 | 8 | 10 | 3 | Parallax |
| High | 4096 / 128 | 9 | 10 | 9 | 14 | 16 | 5 | Mesh |
| Max | 10240 / 192 | 36 | 32 | 24 | 40 | 48 | 8 | Fine mesh materials |

Potato cuts the extra lighting volumes, mesh displacement, spray and material reconstruction. Medium lights Nether surfaces. High adds lit haze and natural ground edges. Max adds full-resolution contact shadows, colored Overworld light propagation, local lamps, dispersion and material reflections. The local lighting and reflection features are experimental. Max's 10240² shadow map has 6.25 times as many texels as High. Lower Shadow Resolution first if GPU memory is tight.

Under **Lighting**, change **Light Shaft Strength** to adjust brightness and **Light Shaft Samples** to smooth visible steps. Under **Rendering Quality**, adjust **Shadow Range** independently of resolution. A smaller range concentrates detail nearby. A longer range spreads the same map over more terrain.

## Preview 29

Follow a lavafall down to the lake. Moving rafts split over hot pockets and short strands of molten rock pull away from the cooling edges. Choose **Lava Surface** and **Lava Radiance** under Materials. Solid magma keeps a stationary crust.

**Nether Light** under Lighting supplies colored illumination to nearby surfaces and, by default, the air between them. Try a soul lantern beside basalt and compare it with a warm lantern. **Surface** skips the haze integration and **Off** disables the local volume. The volume uses compute shaders and terrain submitted by the game. Missing geometry can interrupt the light or let it leak past a wall.

## Preview 28

Look along a brick wall at a shallow angle. Nearby brick faces now stand proud of the wall and the mortar sinks into it. At a tree on grass, move sideways to see tapered roots and blades bending away from the trunk. Keep **Mesh Displacement** and **Natural Borders** enabled for both. Turn on **LabPBR Materials** for authored maps. Plain vanilla tiles can still use native relief with this switch on.

In the End, a much closer gas giant has curved storm fronts, separate cloud and dust layers and a sunlit limb. Choose a sphere or rounded cube under the End controls. Gas Giant Lightning is opt-in.

## Preview 27

Inspect a log beside a patch of flowers and a brick wall. Mesh Displacement is now the default. With Natural Borders on, nearby native logs have rounded corners, raised bark and a spreading root collar on soil. Use **Materials → Surface Depth** for a lower-cost normal or parallax treatment. Natural Borders controls the soil and fine edge shading. Fourteen flower profiles use curved petal and leaf intersections on the existing plant geometry. The [land guide](docs/LAND.md) explains limits and test scenes.

## Preview 26

The weathering pass now follows the same material boundaries as the texture sampler. Stacked logs, continuous stone and sand keep their grain across block joins. Cut ends and built surfaces retain localized edge wear.

## New in Preview 25

Look closely at a tree where it meets grass, then move along the ground toward sand or exposed stone. Bark has deeper vertical fissures, stripped logs keep their pale fibres and flower shapes follow the source sprite. Shadows broaden as the gap between blocker and surface grows. Indirect lighting better respects the color of both surfaces.

In **Materials → Surface Depth**, try the three modes at a grazing angle. Parallax was the default in Preview 25. Mesh displacement subdivides nearby Overworld terrain on supported Iris hardware, with the boundary of each face held in place. The normal-only option costs less. Use Procedural Terrain Relief and Terrain Microstructure for generated surfaces. **Natural Borders** uses nearby blocks recorded by the shadow pass. Preview 28 also supports native logs when LabPBR is enabled and the tile has no authored material.

## Preview 24

**Foundry Materials** adds chipped rock, split wood fibres, overlapping turf and fine sediment to close terrain. Try a stripped log beside an ordinary log and follow the grain around the cut. Under Materials, switch Baked to Procedural for the Preview 23 treatment. Procedural Terrain Relief and Terrain Microstructure control both paths. The shader ZIP includes the [original texture](docs/FOUNDRY.md). Only artists rebuilding it need Blood.

## Preview 23

Look closely at cut logs, sand, snow and rock in sunlight. **Terrain Microstructure** reconstructs full 16-pixel faces and gives them material-specific relief. Natural is the default. Fine adds smaller grains. Off restores the original texel edges. The effect requires Procedural Terrain Relief and skips authored LabPBR materials.

Daylight color now protects neutral highlights and controls very saturated foliage. The Nether has cooling lava rafts with thin incandescent breaks. In the End, look for the dark limb of the planet through translucent rings.

## Preview 22

Walk through a grove at sunset, enter a chapel through stained sunlight and take a soul torch underground. Living Vegetation moves plants and their shadows together. Surface Weathering adds wood fibers, mineral deposits and fine reflections to unmapped terrain. Cave Lighting picks up held items in either hand. Their shadows use visible depth, so offscreen walls can leak light.

Try Mountain and Desert Light on an exposed summit at dawn or a desert at noon. Volcanic Heat follows bright Nether rock. Orbital Light moves the End's illumination with the gas giant. Airborne Particles adds pollen, falling leaves, fireflies, cave dust and embers. Switch it off first to save GPU time.

Solar Eclipse starts off. Choose Partial or Total to preview a transit in daylight. Lens Character adds optional flare, colored edges and shaped highlights with Film Camera. Low Light Vision gently shifts dim outdoor colors. See the [land and light notes](docs/LAND.md) for limitations and comparisons.

## Light and materials

High and Max use a continuous shadow filter. The sun casts tight shadows at contact while the sky lights the surrounding shade independently. With Local Block Light enabled, mapped lights check multiple paths to the emitter to soften shadow edges around openings.

The sky, land and water share an atmospheric sun, moon and skylight model. Watch the sun through tree cover, compare wet and dry stone, and follow a lantern reflection beneath the waterline. Local diffuse bounce and contact shading use nearby surfaces visible to the camera. Filtered shadow maps also control light scattering in the air.

Scattered rain rings disturb exposed water and glossy patches on wet ground. Each reflection sample checks depth at its color source to keep foreground objects out of the reflected background. Ordinary and frosted ice bend light through a thin slab. Clear patches, cloudy seams and trapped air scatter light differently as you move past them. Packed ice and blue ice retain their solid cores.

The material model combines diffuse color, rough reflections, leaf transmission, metal and ice highlights and local emission. The game supplies block light levels. Lamp range is estimated from those levels. Water uses a dielectric interface with angle-dependent reflection, total internal reflection and a depth-checked estimate of the refracted view. These are real-time approximations.

## New in Preview 21

At the edge of a shower, look away from a low sun. Bright strips of rain can carry a primary rainbow and a much fainter reversed band. Look back towards the sun for bright cloud fringes against shaded folds. **Rain Curtains** controls the shafts and bows.

On a clear night the Milky Way turns with the sky. Dark rifts interrupt the distant stars, while moonlight reduces their contrast. Water reflects the broad band. For the luminous coast, enable **Bioluminescence** and try **Surface Pixel Grid → Smooth**. Blue light collects in disturbed water and individual flecks shine through the foam.

**Daylight** and **Tungsten** film stocks warm the narrow edges of bright reflections and backlit silhouettes. Turn off **Film Camera** to see the scene without the lens treatment. Exposure remains independent.

For a night seascape, turn on **Film Camera**, **Long Exposure → 2 seconds** and **Light Trails**. Frame the breaking waves and stop moving. Brief glints leave brighter paths while the shadows average normally. Move the camera to begin another exposure. Light Trails is off by default.

## New in Preview 20

Look west over the ocean in late afternoon. The amber horizon carries into the clouds and the highlights on the water. Swell compression breaks up the foam and leaves a thinner jade lip above the dark trough. Cloud folds cast shadows into the deck and patches of high cloud show through the gaps.

On a snowy ridge, look for subtle wind crust on the snow, layered mineral color across stone steps and fine branches off the pale seams in glacial ice. **Procedural Terrain Relief** controls those details. Authored LabPBR surfaces keep their own materials.

## New in Preview 19

Water now reflects clouds, rain and low mist from the point where the view meets the surface. As you move along a shore, reflected weather follows the landscape and wind. The same correction applies to the Distant Horizons water path.

In the Overworld, **Procedural Terrain Relief** adds pale caps, fine fractures and deeper cyan faces to packed and blue ice. These blocks remain opaque. Authored material maps take precedence when LabPBR is active.

## New in Preview 18

Fog calculations stop once a view ray clears both layers. Water skips the reflected sky where a screen-space hit already fills the reflection. Clouds, waves and mist reuse the coordinates shared by adjacent noise samples. These changes keep the same quality settings and sample counts.

## New in Preview 17

**Biome Atmosphere** under **Sun, Moon and Planets** blends six Overworld responses as you travel. Expect low mist on a cold coast, clearer air over reefs, warm suspended dust, damp woodland haze, wetland fog and a separate cloud belt over high terrain. Surface water uses its local tint to adjust absorption. The atmosphere follows the player's biome, so distant terrain shares the local air. Off restores the previous air and water treatment.

**Biome Weights** in Diagnostics shows the target on top and the smoothed result below. From left to right the columns represent cold coast, warm reef, dry country, wetland, forest and alpine terrain. Black columns indicate no contribution. **Air Extinction** shows the fraction of light lost before a visible surface, excluding the render limit and rain curtains. Empty sky and submerged views appear black.

## Ocean motion

Open ocean now rolls in crossing wave groups. Rain builds taller crests, fine wind ripples break up reflections, and patches of white foam trace the green, backlit lips of the waves. Look across the water from just above sea level for the clearest view of the moving silhouettes.

In **Oceans and Rivers**, Water Surface Displacement defaults to Natural. Micro Ripples controls the fine texture of the reflections and Sea Foam controls whitecaps and coastal froth. Windblown Spray adds mist above nearby breaking crests at low angles. Try a Smooth surface grid for photography. Set displacement to Off to keep the wave lighting on a flat mesh.

## New in Preview 15

- **Reservoir lighting** now combines the available light samples before filtering indirect illumination at three scales. This reduces bright grains on cave walls while keeping the texture of the blocks intact. The extra passes run only in the experimental reservoir mode. High remains the default.
- **Screen Motion** and **History Weight** can now be inspected during long exposures. History Weight shows the fraction of the previous image used by the active camera effect. Long Exposure takes priority when both effects are on.

## New in Preview 14

- **Photography** has a Film Camera switch for stock, focus blur, grain and glow. Exposure and tone mapping remain available with the switch off. Long Exposure averages linear light for 1 to 30 seconds. Hold the camera still until the exposure settles. Move to begin another. It takes priority over the experimental Temporal Smoothing option.
- **Lighting** offers experimental two- and four-bounce paths in the Overworld. Reservoir Lab tries reusing visible samples from the previous frame and neighboring pixels. Start with the spiral mode. The additional paths trade memory and time for a different indirect-light estimate. Lighting changes can leave short-lived residual light.
- **Materials** adds convection, fractured crust and adjustable lava radiance. Local Reflection Rays can find nearby voxel emitters when a water, ice or material reflection leaves the screen. Color and visibility are approximate. Optional propagated voxel light also scatters in the air.
- **Oceans and Rivers** adds optional bioluminescence in disturbed, sky-lit water at night. Dispersion now covers water and clear ice. Rain sweeps with the wind, and distant curtains move through the haze.
- **Sun, Moon and Planets** adds eight procedural lunar phases, adjustable sun and moon scale and a gravitational lens. In the End, try yaw −61.5° and pitch −31°. Shape and bevel also control the black hole.
- **Diagnostics** adds GI history, rejection, confidence and variance views, screen motion and history weight. Use the GI views with a multi-bounce mode selected.

## First look

**Preview 13 water study.** Try Oceans and Rivers → Water Currents → Voxel and Water Surface Displacement → Natural. Look for a split current at posts, broken foam below waterfalls and localized bubbles directly above soul sand and magma. In Survey, white arrows point downstream, navy marks quiet water, teal marks speed, amber marks shear, violet marks bubble sources and pink marks missing data. The voxel solver needs Iris compute shaders and custom images. It infers nearby flow from surface heights within the same block layer. A shallow leading edge can act as an outlet, and missing cells fall back to the visible slope. Surface remains the default. These visual effects leave game physics unchanged.

Put the intact `Halcyon-Native.zip` in your instance's `shaderpacks` directory. Select Halcyon-Native in Iris. Begin with High at a riverbank, with a view of the shaded shore and a sunlit bed. Dive below the surface and look down. In the End, face west and slightly north, about 27 degrees above horizontal.

- **Surface Pixel Grid** defaults to 16×16 for water, wet surfaces and ice. Try Smooth for continuous ripples, or 8×8 through 256×256 to match a texture pack.
- **Oceans and Rivers** controls wave strength and water clarity. Water responds to biome tint, cover and depth. Crossing swells, traveling wave groups, and broken foam give open water a less repetitive surface. Water Currents adds downhill motion to ripples and foam. Surface is the default. Water Surface Displacement uses Iris custom images to move open, mapped water near the player. The waves taper at banks, under low ceilings and near a swimmer. They do not change swimming or boat physics. Voxel and Survey are experimental modes for Iris with custom image support. Light patterns move across shallow beds. Falling water carries vertical strands of spray. Splash Lighting softens nearby droplets and picks up local light. Switch it off for custom splash artwork.
- **Sun, Moon and Planets** controls silhouette, planet size and bevel. Rounded cube planets and curved square rings are the default. The End has a warm gas giant with a swirling storm, a distant Overworld with its moon and sun, and a drifting comet. The companion system and comet have separate switches. Gas Giant Lightning starts off.
- **Materials** offers experimental opaque reflections and optional LabPBR materials with normal maps, hardcoded metals, emissive channels, material AO, porosity, subsurface tint, and bounded parallax occlusion mapping.
- **Lighting** includes Lighting Contrast for stronger direct light and deeper shade. High uses a 4096² shadow map and Max uses 10240². It also adds experimental voxel light propagation and screen-space contact shadows, along with Local Block Light for solid Overworld terrain. Nearby mapped sources cast directional shadows and retain their emission color. Local Block Light starts off in High.
- **Photography** offers optional depth of field with Photographic Aperture and Focus Distance. It also includes Eye Light, Center Weighted, Adaptive, and Manual exposure plus Neutral, Daylight, Tungsten and Monochrome treatments, exposure compensation, highlight glow and grain. Silhouette Smoothing softens stair steps on leaves and angled edges while preserving the texture on flat block faces. Set it to Off for raw outlines.
- **Diagnostics** includes White World, normals, depth and HDR luminance. Use Shadow Map Visibility for the sun shadow before clouds. Direct Sun and Moon, Sky and Ground Fill, Block Lighting, Screen-Space Occlusion, Diffuse Bounce, Contact Shadows and Block and Sky Levels isolate the opaque lighting passes before camera effects. Oceans and Rivers includes opt-in Water and Ice Dispersion.
- **Rendering Quality** sets the contact-shadow buffer to 25%, 50%, 75%, or 100% when contact shadows are enabled. It also varies shadow range and sampling costs. Reduce Indirect Light Samples and Light Shaft Samples first on slower hardware. All four profiles preserve your selected color treatment, grid and sky shape.

## Scope

This preview has run in isolated Minecraft Java 1.21.11 worlds with Fabric, Iris 1.10.6-vibris.3 and Sodium 0.8.6 on NVIDIA hardware. Test other configurations before depending on them. Start with vanilla terrain rendering. Overworld Distant Horizons and Voxy adapters are experimental. Distant geometry uses simpler water and lighting. Voxy needs a distinct client build and remains unverified in game. Custom dimensions remain untested.

Screen rays lose information at the edges. The optional voxel fallback only approximates nearby offscreen emitters. Overlapping glass, water and ice have limited layer support. Underwater light patterns are an approximation on sunlit terrain below the camera. Ice assumes up to one block of thickness. Rain ring coverage uses skylight as an estimate of exposure, so individual rings can appear away from game particles. Temporal effects, depth of field and long exposure remain under development.

This AI-assisted project uses original GLSL, native procedural materials, six OpenAI ImageGen planet textures and the textures supplied by Minecraft or your resource pack. See docs/ORBIT_TEXTURES.md in the source tree for prompts and attribution. It has no runtime dependency on another shader pack. No public distribution license has been selected. This project is unaffiliated with Mojang, Microsoft and Iris.

See `AGENTS.md`, `docs/ROADMAP.md`, `docs/DESIGN.md`, `docs/PLAYTEST.md` and `docs/STATUS.md` in the source tree for development and verification. Build with `python -B build.py`. The runtime archive contains only this readme and the generated shader pack.
