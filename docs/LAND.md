# Light on land · Preview 31

## Terrain and foliage

The [wall](../out/play-161/frames/courses.png) compares cobblestone, mossy cobblestone, cobbled deepslate, oak planks and spruce planks. The cobbles have lifted centers and recessed joints. Moss grows in groups along the joints. Board ends are staggered across four rows. Iron nailheads use the specular and normal response. Mesh displacement moves the stones and boards. Nails are shaded detail.

Look up along [sideways logs](../out/play-161/frames/underside.png) or down along [a root collar](../out/play-161/frames/collar.png). Six per-face bits in the support volume distinguish a hidden neighbor from an open edge. A missing support seals the join against that face. Rounded timber fades over 12–24 blocks. Ordinary relief fades over 6–17 blocks. Root strips taper down to the ground and fade over 9.5–13.5 blocks. Their length depends on neighboring soil and gaps.

[Meadow](../out/play-161/frames/wildflowers.png) and [flowers](../out/play-161/frames/petals.png) show rough grass and different petal responses. Near the camera, the color and shadow passes share cutout shapes for grass, ferns and leaves. Wind increases with rainfall. The leaf silhouettes still occupy the underlying game surfaces and fade to the original sprite between 6 and 12 blocks. Three tapered tubes make each fork from visible bark into a neighboring leaf cell. They fade between 7 and 11 blocks. Branches need mesh displacement, natural borders and a populated support volume. They have no separate geometric shadow caster.

## Preview 29

## Fire and basalt

The [Nether viewer](../out/Nether.html) compares the same lake, falls and two-lantern chamber. Select **Moving crust** and drag the time slider to follow the edges of the hot channels between the plates. **Materials → Lava Surface** selects the pack texture, Convection or Fractured Crust. **Lava Radiance** scales the heat from molten rock and magma, including the local light cast on nearby terrain. Start at 1.0. The 0.5 setting leaves more detail in bright flows and casts less light.

**Lighting → Nether Light** controls a grid around the camera. **Surface and Haze** lights stone, steps and airborne haze. **Surface** skips the air samples. **Off** skips the grid and keeps the broader block light and directional ambient shading. The camera can see the effect of emitters up to eight grid steps from their source. The grid has 64 × 32 × 64 cells and fades near its edges. Only geometry submitted before the Nether lighting pass can contribute. A culled wall can leak light and a culled lamp can stop lighting the room.

## Terrain and sky · Preview 28

Open the [matched comparison](../out/Relief.html) and drag the split across the oak beside the poppy. Both builds use Mesh Displacement. Select **Root collar** to follow the buttresses into the turf, **Wildflower bed** for the individual flower heads and **Masonry** for the five wall finishes. The viewer links to the local capture folders.

For this treatment, enable **Procedural Terrain Relief**, **Terrain Microstructure**, **Natural Borders** and **Living Vegetation**. Use stock textures for the comparison. Enable **LabPBR Materials** to load authored maps. Choose **Mesh Displacement** under **Materials → Surface Depth**. Existing saved overrides can keep an older depth mode.

[Compare Preview 22 and 23](../out/Realism.html) in the quarry, below the canopy, underground, in the basalt delta and in the End. Use the split control on the post beside the lantern, then on the cut end of the horizontal log.

## Reading the surface

[Foundry Materials](FOUNDRY.md) selects the terrain source. **Baked** uses the original offline fields in the pack for close relief. **Procedural** uses the analytic fine detail from Preview 23 with the current pigment, bark and lighting. Both settings share the same treatment of plant sprites, lava and authored blocks.

[Terrain Microstructure](../shaders/lib/surface.glsl) works with **Procedural Terrain Relief**. Off keeps the block texels. Natural blends adjacent opaque texels on eligible 16-pixel faces and supplies the missing fine scale with material-specific normals and color. Fine adds a smaller grain when the camera is close enough. Larger tiles keep their existing sampling. The reconstruction checks the apparent sprite extent, so a cropped model face can fall outside the supported set. The original LabPBR material takes priority wherever the pack reports an authored surface.

- **Rock and sand** share broad local color with different relief. Follow one fracture across nearby faces. Its two walls should catch light differently. Sand should have individual dark grains up close, with no sharp grain at the horizon.
- **Logs and boards** follow different grain directions. Cut rings belong on the ends of logs. A wood block with bark on all faces keeps bark on the ends too. Inspect a fallen trunk beside an upright post.
- **Grass and flowers** keep their biome tint. Short crossing strokes break up the ground. Near the camera, the terrain and shadow passes reconstruct the same 16-pixel cutout contour. This step fades out at 12 blocks, skips crops and seagrass and leaves mapped plant cards intact. A custom 16-pixel sprite on an eligible plant still goes through it. The [flower profiles](#flower-profiles) replace selected heads inside the original mesh.
- **Nether** channels break through darker crust and harden into stationary seams on magma. With Procedural Terrain Relief and Terrain Microstructure enabled, the lava pattern varies inside the block grid. The grid control still applies to water.
- **End** light falls off toward the dark side of the giant. Compare the rings as they cross the disk, open sky and the shadow. The rounded cube remains the default. The spherical option uses the same illumination model.

### Surface Depth

The normal, parallax and displacement options share the [coarse height field](../shaders/lib/height.glsl) for ordinary materials. Mesh logs have a separate deformation around the entire trunk. The [material shader](../shaders/lib/generated.glsl) derives a matching slope and cavity term. Finer detail comes from the selected Foundry path. Colored inclusions change roughness independently of the matrix. Exposed bark has deeper shaded fissures and larger slopes across the grain than stripped wood. Snow retains its separate optical treatment.

| Mode | Geometry | What to look for |
| --- | --- | --- |
| Normals | Original faces | Grain responds to light without a view-dependent offset. |
| Parallax Occlusion | Original faces | A seven-layer intersection with linear refinement moves procedural pigment and slopes together. LabPBR retains its own texture-height march. |
| Mesh Displacement (default) | Overworld solid faces | Up to 20 divisions per edge for logs, 24 for stone bricks, 28 for fired clay and 12 for ordinary relief. General relief fades from 4 to 10 blocks. The rounded log section fades from 7.5 to 15 blocks. |

Select **Procedural Terrain Relief** and **Terrain Microstructure** for native surfaces. A measured 16-pixel extent gates generated materials. A larger square authored normal atlas can supply mesh height from alpha. The shader pins ordinary sprite boundaries and uses the original face for directional shadow lookup. Exposed log sides and ends share their displaced rim. Mesh displacement does not change collision, shadow caster geometry or distant terrain. A partial face with unusual UVs can be misclassified. On hardware without optional tessellation the solid pass uses the original geometry.

The generated values feed the same shading inputs as the LabPBR decoder. These include dielectric reflectance, perceptual roughness, occlusion, porosity and scattering. They are estimates for material families. They do not write resource pack files. A resource pack with authored channels takes priority. Test a custom atlas with LabPBR turned on before comparing the two paths.

### LabPBR channel coverage

[Material decoding](../shaders/lib/labpbr.glsl) and [fallback finishes](../shaders/lib/generated.glsl) operate separately. If a stone tile only supplies normals and occlusion it keeps those values and gets a rough stone finish. The shader checks both the hit and the tile center. Sparse imagery and a neutral center can still confuse automatic detection.

| Map | Use in the renderer |
| --- | --- |
| Normal RG | Rebuild tangent-space Z and orient the surface, including mirrored faces. |
| Normal B | Multiply local ambient occlusion by the authored cavity signal. |
| Normal A | Trace height in terrain parallax mode or move vertices in the Overworld solid mesh. Full square tiles of at least 16 pixels can supply height on ordinary unit blocks outside the named families. Partial models retain their original silhouette. |
| Specular R | Convert smoothness to perceptual roughness for the reflection lobe. |
| Specular G | Use dielectric reflectance below 230. Codes 230–237 select measured conductor data. Higher codes use albedo as conductor reflectance. |
| Specular B | Select porosity through 64 and subsurface scattering above it. Porosity affects wet surfaces. |
| Specular A | Use 0–254 for emission and reserve 255 for none. Authored emission replaces the stock estimate on emissive texels. |

Unknown opaque faces receive fine grain and a dielectric finish where appropriate. They need an authored height map to displace. Clear ice and water have their own optical paths. No new textures are required for the native materials.

### Natural Borders

A 64 × 32 × 64 camera-relative volume stores nearby material tags and grass tints from the shadow pass. The allocation costs 512 KiB. Only level top faces blend into sand or neighboring stone. Two groups of leaning grass blades cast short approximate shadows over the stone. Their shadows use a fixed offset. These are shaded details on the surface.

The [log mesh](../shaders/lib/log_geometry.glsl) retains broad flat faces and rounds each corner with a 0.30-block radius. It adds a second signed displacement along the bark. Stripped posts retain the rounding and exposed fibres. The shadow pass records which timber ends have faces in two free bits of the soil map. A missing support can mean that every face of the foundation was culled. Where no cap was submitted, the mesh meets the original footprint unless the roots already cover it. Two aligned logs share clearance at the join. Turning Natural Borders off removes this occupancy information and selects ordinary height displacement for wood.

Upright bark over dirt or turf develops seven uneven root lobes. Their profiles widen as they approach the ground and sink up to 0.038 blocks. The same seed places forked root traces on the soil. The [geometry stage](../shaders/program/terrain.geom.glsl) extends each rib into a tapered strip with five cross sections. It unwraps the parent bark along the top and sinks the tip into supported soil. Living Vegetation adds curved blades leaning away from the bark and smaller tufts anchored to displaced turf triangles. The blades fade between 3.4 and 5.6 blocks at the trunk and between 3.1 and 5.6 blocks on open grass. The raised roots fade from 4.5 to 7.3 blocks. Fine forks and distant grass use shading. In the two lighter depth modes only the four bottom corners flare. A buried support qualifies under a second upright log with soil on at least two sides. This can include player-built posts. A detected authored log face disables native rounding and growth for that log to avoid open joints.

### Masonry and exposed edges

[Brick courses](../shaders/lib/masonry.glsl) follow the wall across block boundaries. Clay uses twice as many courses as stone. The height field, mortar shading and edge normals follow the same chipped outline. Moss collects in patches, fractured bricks carry branching checks and deepslate keeps a cooler face. Compare narrow joints at a grazing angle. The mesh allocates more vertices to the joints. It raises the brick face and lowers the mortar around the original wall plane. Six face bits in the nearby volume let matching coplanar neighbors share a recess across a block boundary. A four-way join needs all four faces. Stepped edges, mixed materials and missing neighbors retain a sealed boundary. Narrow grooves can flatten as the mesh coarsens.

[Edge shading](../shaders/lib/edge_finish.glsl) rolls the normal near an exposed edge of eligible full blocks. The width varies by material. Touching solids keep a continuous plane when the occupancy map sees the neighbor. Culled neighbors can give a false edge. This treatment leaves the silhouette and collision unchanged.

### Flower profiles

[Analytic petals](../shaders/lib/flowers.glsl) use the original sprite for stem height and pigment. Poppies have wide overlapping petals, cornflowers have pointed rays, dandelions have narrow florets and daisies have a golden disc. Red, orange, white and pink tulips form cups. Alliums have a rounded cluster and azure bluets have four lobes. The camera and shadow rays intersect the same forms on the existing crossed plant planes. A central stalk and tapered leaves share a common root on both planes. A bare stem stays bare. Separate [cluster shapes](../shaders/lib/bloom_clusters.glsl) give the blue orchid lateral petals, the lily of the valley hanging bells, the torchflower a spike and the wither rose a dark layered bloom. Those four use procedural pigments.

At a distance between 10.8 and 12 blocks each plant switches back to its source sprite. The transition can pop. The planes constrain coverage at steep angles and still supply depth. Tall flowers, ground-cover sprites and other unmapped plants keep their sprite contours. A custom 16-pixel texture may qualify even when its painted flower differs from the stock species. The visible and shadow passes both check for authored maps at the tile center.

## End sky

In **Sun, Moon and Planets**, choose **Celestial Shape → Round** for a sphere. The rounded cube is the default. **Gas Giant Size** changes the distance to the center from the default 2.93 half-widths. [Perspective intersections](../shaders/lib/void.glsl) put the rings and transit moon on the correct side of the giant along each ray. The camera stays at a fixed astronomical viewpoint as the player walks.

[Three vortices](../shaders/lib/giant.glsl) distort the lower copper and teal bands. A separate condensation layer casts shadows. A thin dust volume samples density and incoming light in four slices at nine or more cloud steps and two slices below that. This is an approximation for real-time sky rendering. **Gas Giant Lightning** is off by default. Enabling it adds a local discharge in a cloud bank on the night side, with one slow cycle every 12 seconds.

## Specialist review

Give each reviewer the same archive, scene pair and camera settings. Ask for one visible improvement, the remaining defect and a test that would expose a regression. Keep release routing, integration and the final archive with a single owner.

| Specialty | Assignment | Evidence |
| --- | --- | --- |
| Botanical materials and alpha coverage | Trace the finest grass blade and flower stem through the sprite and its shadow. Restore the individual petal contour and pigment without widening the stem. Examine tall grass where the two halves meet. | Compare Wildflowers, Summer rain and Bark and roots. Run `botanical_checks.py` and `flora_checks.py`. |
| Terrain geometry and materials | Compare stripped and natural timber on all three axes. Follow the grain across a join. Check the edge of a displaced face at a grazing angle and the fallback when authored maps are present. | Inspect Stacked bark and Across the ground. Check the meadow query and run `terrain_mesh_checks.py`, `surface_checks.py` and `generated_checks.py`. |
| Shadow sampling and ground contact | Vary the blocker distance at a fixed sun size, then change the angular size alone. Check the ground around a trunk and grass crossing a stone border. Look for detached shadows, stair steps and repetition. | Compare At the sand line and Spruce and stone. Measure 10–90% edge width in `shadow_checks.py` and test the neighborhood in `ground_edges_checks.py`. |
| Diffuse transport and local emitters | Hold exposure fixed. Replace a red donor with a black one, then block the path. Check that a warm light does not pass through the pillar and that torch removal clears the color. | Compare Torch by the pool with Torch removed. Check `transport_checks.py`, `lighting_checks.py` and `lamp_checks.py`. |

## Other scenes

Follow a shadow from a moving branch across the ground. Walk under colored glass, then take two different lights underground. In the Nether look along the foot of a basalt column. In the End check that a moving light belongs to something in the sky.

[Preview 21 and 22](../out/Land.html) · [Standard and detailed settings](../out/LandDetail.html) · [Eclipse and handheld lights](../out/Transit.html) · [Reproduce the comparisons](PLAYTEST.md#land-and-light)

The comparison pages live beside the local captures. The repository includes the generator. The [build record](STATUS.md) identifies the exact archives and remaining checks.

## Controls

| Iris page | Start here | For a photograph |
| --- | --- | --- |
| Materials | Natural weathering, moving plants, airborne particles and volcanic heat | Try Detailed on each separately. Natural Relief controls the underlying grain. |
| Lighting | Colored Sunlight and Cave Lighting on | Enable Local Block Light for a mapped candle lighting its neighbors. |
| Sun, Moon and Planets | Mountain and Desert Light and Orbital Light on | Solar Eclipse offers a natural cycle or fixed partial and total studies. Select the round or beveled silhouette here. |
| Photography | Clean lens and Low Light Vision | Try Cinema against the sun, Vintage with a bright point near a frame edge. Open the aperture for out-of-focus highlights. |

## Implementation and limits

These are effects in the renderer. A passing image cannot establish that a process was simulated. In particular the pack keeps no per-block calendar, deposited leaves, evolving oxide, falling sand simulation or persistent heat map. Each group below pairs its visible behavior with its constraints.

### 1. Terrain and construction

| # | Visible behavior | How it works |
| --- | --- | --- |
| 01 | Bark catches narrow bands of sunlight | The block axis selects the long grain, displaced bark and exposed cut surfaces on standing and laid logs. |
| 02 | Planks read differently from living trunks | A shallower, transverse fiber normal leaves the original atlas visible. |
| 03 | Exposed wood pales | Skylight weights broad, position-dependent bleaching. The apparent age stays fixed. |
| 04 | Metal reflects along a brushed axis | The half-vector highlight has different widths along the two tangents. |
| 05 | Unwaxed copper picks up green patches | A dedicated ID and warm-texel mask exclude iron, gold and waxed copper. No block state changes. |
| 06 | Some edges look rubbed smooth | Keep abrasion on cut ends and constructed surfaces. Skip artificial edges on faces with continuous grain. |
| 07 | Stone carries damp streaks and warmer deposits | Broad changes follow world coordinates across the original strata. |
| 08 | Humid rock grows darker and greener | Pine and marsh weights select patchy moss on illuminated stone. |
| 09 | Dust accumulates on ledges and recedes in rain | Face direction, contact and exposure control the deposit. |
| 10 | Snow, stone and sand throw brief points of light | Detailed mode filters the glint area with distance and gates it by lighting. |

[Surface code](../shaders/lib/patina.glsl) · [GPU checks](../tools/land_surface_checks.py). Authored LabPBR surfaces retain their own detail. The patina pass changes only the shading. Mesh Displacement adds geometry separately.

### 2. Vegetation and movement

| # | Visible behavior | How it works |
| --- | --- | --- |
| 11 | A gust travels across multiple plants | The visible and shadow vertices evaluate the same wind field on rest positions. |
| 12 | Grass bends from its roots | Stem height comes from the block midpoint. Tall grass spans two halves. |
| 13 | Flowers rock more gently | Shorter reach and a separate tip response preserve petal color. |
| 14 | Spruce resists wind | Conifers bend and twist less than broad crowns. |
| 15 | Broad leaves, tropical foliage and vines have different sway | Shared crown corners move together. Vines have a short travel limit. |
| 16 | Fine movement follows a large bend | Smaller harmonics add flutter, which fades with distance. |
| 17 | A canopy has cool undersides and warmer tips | Skylight, face orientation and irregular patches modulate green tissue. |
| 18 | Leaf veins interrupt backlight | A procedural midrib and side veins break up transmission. |
| 19 | Grass blades brighten toward their tips | Curved normals, root shading and tip transmission stay separate. |
| 20 | Pollen catches the sun | A short traversal through world-space cells stops at the first visible depth. |
| 21 | Leaves turn and fall in wooded air | Individual paths fade out before repeating. No collision or ground litter persists. |
| 22 | Warm points pulse around trees after dusk | Forest, skylight, weather and time gate the fireflies. These are shader particles. |

[Plant code](../shaders/lib/flora.glsl) · [Airborne particles](../shaders/lib/motes.glsl) · [Motion checks](../tools/flora_checks.py). The particle budget covers six cells in Standard and ten in Detailed. Close to the camera a soft fade prevents a single particle from filling the frame.

### 3. Windows, fire and sunlight

| # | Visible behavior | How it works |
| --- | --- | --- |
| 23 | Blue, yellow and red window light reaches nearby stone | Compare the nearest colored caster against opaque shadow depth. Several stacked panes cannot all contribute independently. |
| 24 | Canopy shadows carry a little leaf color | Light passing through thin tissue picks up its atlas tint. Solid walls still occlude it. |
| 25 | Nearby colors spill into the shade | The existing indirect gather favors nearby saturated sources and bounds very bright returns. Offscreen emitters can be missing. |
| 26 | A candle has a warm core and a darker wick | Select flame texels before adding light. |
| 27 | Nearby candles flicker out of phase | The emitter position seeds three oscillations. Local Block Light also varies mapped emission and source radius by type. |
| 28 | A solar transit crosses the noon sky | In Natural cycle, game days 4, 36 and every 32 days thereafter share a transit near tick 6000. Default is Off. |
| 29 | The sun narrows to an arc and then a corona | The occulting limb follows the chosen celestial shape. Coverage for lighting uses a circular approximation. |
| 30 | Outdoor light fades and stars appear during totality | The direct beam and ambient sky dim independently. The moonlight calculation stays intact. |
| 31 | Small openings change the shape of soft shadows | A weighted aperture removes the occluded portion of the solar filter. Resolution limits the crescent detail. |

[Shadow filtering](../shaders/lib/shadow.glsl) · [Transmission](../shaders/lib/transmission.glsl) · [Light tests](../tools/transmission_checks.py)

### 4. Underground

| # | Visible behavior | How it works |
| --- | --- | --- |
| 32 | A torch travels with either hand | Each side uses its own item, light level, position and range. Positions assume a right-handed player. |
| 33 | Soul, redstone and neutral lights retain different colors | Item mappings pick a spectrum. A positive unmapped light level falls back to warm light. |
| 34 | Pillars interrupt handheld light | Eight depth samples per active hand trace toward the lamp. A thin or offscreen blocker can leak. |
| 35 | Amethyst flashes different colors as the view moves | Three angular lobes suggest dispersion on opaque facets. They do not transmit a refracted view. |
| 36 | Sculk veins pulse and an active sensor responds | Cyan texels carry the pulse. A separate block-state tag brightens the active sensor. The wider pulse is procedural. |
| 37 | Deep passages take on a cool mineral haze | Height along the view segment and sky access control absorption. The near field stays clear. |
| 38 | Lit cave air reveals floating dust | The camera's local block light gates nearby motes. It cannot represent every pool of light in a long tunnel. |

[Held lights](../shaders/lib/lamps_in_hand.glsl) · [Cave materials](../shaders/lib/cave.glsl) · [Occlusion tests](../tools/cave_checks.py)

### 5. Mountains and deserts

| # | Visible behavior | How it works |
| --- | --- | --- |
| 39 | A ridge holds peach light at sunset | Exposed rock and snow get a short warm grazing response above the valley. |
| 40 | The upper sky deepens on a climb | Camera altitude reduces low-altitude scatter toward the zenith. |
| 41 | Thin branching frost forms on exposed ledges | A sixfold field fades with sun height, shelter and pixel footprint. |
| 42 | Sand skims the ground in loose streaks | Short wind-driven filaments appear on exposed granular faces in dry biomes. |
| 43 | A distant desert floor shimmers | Reflect a narrow band of the scene across the apparent horizon with foreground depth rejection. This needs distant pixels in view. |

[Uplands](../shaders/lib/uplands.glsl) · [Desert mirage](../shaders/lib/desert.glsl). Climate comes from the smoothed biome around the eye. A distant biome may inherit the observer's climate.

### 6. Nether

| # | Visible behavior | How it works |
| --- | --- | --- |
| 44 | Orange heat appears inside fractures | The procedural joints stretch along basalt and break into shorter sections on Nether rock. Block light estimates heat, so other bright sources can activate cracks. |
| 45 | Ash settles on cooler tops | Face orientation and local heat select powdery deposits. |
| 46 | Ash and embers rise at different intensities | The local light level shifts the balance between hot fragments and dark particles. |
| 47 | The air distorts above a hot edge | A depth-aware search below the receiving pixel bounds the displacement and protects foreground silhouettes. |

[Rock](../shaders/lib/heat.glsl) · [Distortion](../shaders/lib/refraction_heat.glsl) · [Heat checks](../tools/heat_checks.py)

### 7. The End

| # | Visible behavior | How it works |
| --- | --- | --- |
| 48 | The giant drifts and the island key follows | A five-minute path shares an axis between sky and terrain. |
| 49 | Ring shadows cross the island belt | A repeating local projection uses the visible ring profile. It is an artistic approximation to the orbital geometry. |
| 50 | A satellite travels across the giant | Signed orbital depth switches between front and rear occlusion with companions enabled. |
| 51 | Narrow streams of stellar dust curve behind the rings | Filtered knots and tails stay in the sky layer behind opaque terrain. |
| 52 | Edges of End stone and purpur change hue | World-space veins carry a view-dependent pearly reflection. |

[Orbital geometry](../shaders/lib/orbit.glsl) · [Sky](../shaders/lib/void.glsl) · [Motion tests](../tools/orbit_checks.py)

### 8. Photography

| # | Visible behavior | How it works |
| --- | --- | --- |
| 53 | Bright sun produces a horizontal streak or six rays | Four HDR samples and depth tests reject foreground cover. The wide field rejects flat white backgrounds. |
| 54 | Faint colored ghosts follow the optical axis | Pupil size and position differ between Cinema and Vintage. |
| 55 | Edges separate slightly by color | Lens Character uses a small radial channel offset. Clean bypasses it. |
| 56 | Focus changes slightly alter framing | A small lens magnification follows the focus control. |
| 57 | Out-of-focus points narrow near the frame edge | Aperture sampling clips the pupil and keeps a nearer focused edge in front. |
| 58 | Grain changes texture between film treatments | Fine and clustered signals use different weights. Grain amount remains independent. |
| 59 | Dark scenes lose color while bright lamps keep theirs | The Overworld rod response combines local luminance and exposure or eye light. Night vision suppresses the effect. |

[Flare](../shaders/lib/flare.glsl) · [Lens](../shaders/lib/focus.glsl) · [Display](../shaders/lib/print.glsl) · [Camera checks](../tools/photo_checks.py). The film bypass and diagnostic modes keep their clean paths.
