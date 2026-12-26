# Halcyon Native · Visual reference atlas

[Master plan](ENVIRONMENTS.md) · [Biome directions](BIOMES.md) · [Renderer roadmap](ROADMAP.md)

Each numbered pair starts with a visible cue. The arrow leads to an implementation proposal. Numbers follow the 37 uploads in order. Each source key gives the first eight characters after the clipboard prefix. All 36 visible scenes have ten cues each. Slot 21 contains ten independent validation checks. It has no visible scene.

**Reading the colors.** The first five swatches are median RGB values near the 5th, 25th, 50th, 80th and 98th percentiles of image luma. The sixth is the median of pixels in the top 1% by RGB channel spread. Samples use every third pixel on both axes, opaque pixels only, with display RGB weighted 0.2126, 0.7152 and 0.0722. Use their spacing to compare relative values after display mapping. Lighting and absorption need separate linear calibration.

AI-assisted visual analysis of user-supplied references. The images serve as private direction only. The names below describe what to test in Halcyon. They do not identify the original artists or imply redistribution rights.

| Source | Direction | Main study |
| --- | --- | --- |
| 01 | [A summit in and out of cloud](#ref-01) | Cloud layers / Alpine weather |
| 02 | [Pines above the mist](#ref-02) | Canopy depth / Valley mist |
| 03 | [Limestone in broken sunlight](#ref-03) | Rock relief / Clear alpine light |
| 04 | [Last light on the glacier](#ref-04) | Snow / Broken sunlight |
| 05 | [Fire beneath charcoal](#ref-05) | Magma / Heat and crust |
| 06 | [Embers at blue hour](#ref-06) | Embers / Local illumination |
| 07 | [Lava falling into the sea](#ref-07) | Lava falls / Steam |
| 08 | [A fountain of molten rock](#ref-08) | Lava fountains / Particle motion |
| 09 | [Inside a blue ice arch](#ref-09) | Ice / Transmission |
| 10 | [Sun through an iceberg](#ref-10) | Glaciers / Ice and water |
| 11 | [A sheltered coral lagoon](#ref-11) | Reefs / Optical depth |
| 12 | [The hanging lake](#ref-12) | Waterfalls / Elevation |
| 13 | [Willows over still water](#ref-13) | Still water / Leaf transmission |
| 14 | [Sun through the avenue](#ref-14) | Light shafts / Dappled shadows |
| 15 | [Rain in the fjord](#ref-15) | Rain / Shoreline response |
| 16 | [Redwood cathedral](#ref-16) | Bark / Relative scale |
| 17 | [Moonrise over red mesas](#ref-17) | Moonrise / Terracotta |
| 18 | [Light in the slot canyon](#ref-18) | Color bounce / Canyon light |
| 19 | [Arches in suspended sand](#ref-19) | Dust / Atmospheric perspective |
| 20 | [Coastal sentinels at sunset](#ref-20) | Grass / Grazing sunlight |
| 21 | [Transparent source](#ref-21) | No scene / Validation only |
| 22 | [Thunderheads over the bay](#ref-22) | Storm clouds / Water reflections |
| 23 | [Lightning across the skyline](#ref-23) | Branching lightning / City lights |
| 24 | [Blue flowers below the glacier](#ref-24) | Flowers / Distance filtering |
| 25 | [Luminous tide](#ref-25) | Night surf / Disturbance |
| 26 | [A river of stars](#ref-26) | Stars / Dust lanes |
| 27 | [The inhabited nightside](#ref-27) | Planetary limb / Nightside |
| 28 | [Silver filaments](#ref-28) | Nebula / Negative space |
| 29 | [Weather from orbit](#ref-29) | Cloud bands / Vorticity |
| 30 | [A storm larger than a moon](#ref-30) | Gas giant / Satellite |
| 31 | [A ribbon of sunrise](#ref-31) | Atmospheric rim / Silhouette |
| 32 | [Ice-white rings](#ref-32) | Ring structure / Antialiasing |
| 33 | [The rising arc](#ref-33) | Ring depth / Terrain light |
| 34 | [Daylight over the rings](#ref-34) | Orbital haze / Daylight |
| 35 | [Worlds above cloud towers](#ref-35) | Companions / Cloud relief |
| 36 | [Towers beneath a broken moon](#ref-36) | Celestial scale / Haze |
| 37 | [Flight over dry canyons](#ref-37) | Distant terrain / Relief |

<a id="ref-01"></a>

## 01 · A summit in and out of cloud

**Cloud layers / Alpine weather** · 500 × 750 · `d622785a`

`#46494C` · `#858787` · `#B9B9BA` · `#CFD1D4` · `#FFFFFF` · Accent `#3B4049`

[Jagged Peaks](BIOMES.md#jagged_peaks), [Windswept Hills](BIOMES.md#windswept_hills)

1. The upper needle almost disappears → Let a high cloud layer intersect the summit at world altitude.
2. A lower spur cuts sharply through white → Open irregular windows in that layer with broad density variation.
3. The base vanishes beneath a second bank → Give valley fog its own ceiling and falloff.
4. Thin streamers trace the left slope → Stretch smaller wisps along the prevailing wind.
5. Pale tendrils cross dark stone → Stop atmospheric integration at the first opaque surface on each ray.
6. The face carries long diagonal grooves → Preserve directional normal detail through wet highlights.
7. Damp ledges glint softly → Lower stone roughness in exposed patches while keeping sheltered recesses matte.
8. Olive flecks interrupt slate gray → Retain subtle moss hues as overcast light cools the rock.
9. Dark folds remain legible under cloud → Feed diffuse skylight into creases in proportion to their sky visibility.
10. Sky and fog nearly merge → Match their scattered light at the horizon while retaining faint cloud texture.

<a id="ref-02"></a>

## 02 · Pines above the mist

**Canopy depth / Valley mist** · 474 × 750 · `72af743c`

`#232716` · `#5F664E` · `#A3A998` · `#E4E5E0` · `#F4F5F2` · Accent `#68734A`

[Grove](BIOMES.md#grove), [Windswept Forest](BIOMES.md#windswept_forest), [Birch Forest](BIOMES.md#birch_forest), [Old Growth Birch Forest](BIOMES.md#old_growth_birch_forest), [Pale Garden](BIOMES.md#pale_garden), [Taiga](BIOMES.md#taiga), [Snowy Taiga](BIOMES.md#snowy_taiga), [Old Growth Pine Taiga](BIOMES.md#old_growth_pine_taiga), [Old Growth Spruce Taiga](BIOMES.md#old_growth_spruce_taiga), [Swamp](BIOMES.md#swamp)

1. The nearest needles approach black-green → Preserve fine leaf silhouettes against luminous air with coverage-aware filtering.
2. Olive crowns overlap in distinct tiers → Let each successive canopy lose contrast according to the air between layers.
3. The saddle disappears before the summit → Concentrate mist below exposed ridges with a soft upper boundary.
4. Several pine tops rise above the veil → Sample density along the view ray even when the camera sits below fog.
5. A bare branch stands out on the right → Keep thin wood edges stable through temporal filtering.
6. Light pools behind the central trunks → Let canopy gaps admit broad shafts into humid air.
7. The low forest stays dark beneath bright sky → Weight woodland ambient light by overhead shelter.
8. The summit rock shows through sparse crowns → Let stone and foliage retain distinct values under the same haze.
9. The sky is warm ivory → Desaturate the zenith under thick overcast and retain a faint warm horizon.
10. Tree contours soften unevenly across the frame → Drift low patches through the forest at different speeds by height.

<a id="ref-03"></a>

## 03 · Limestone in broken sunlight

**Rock relief / Clear alpine light** · 1200 × 1600 · `3bfb6ee6`

`#292F35` · `#5A5C5C` · `#888680` · `#BAC3CB` · `#ECECE6` · Accent `#5E85C0`

[Stony Peaks](BIOMES.md#stony_peaks), [Snowy Slopes](BIOMES.md#snowy_slopes), [Windswept Hills](BIOMES.md#windswept_hills), [Windswept Gravelly Hills](BIOMES.md#windswept_gravelly_hills), [Meadow](BIOMES.md#meadow), [Windswept Savanna](BIOMES.md#windswept_savanna), [Dripstone Caves](BIOMES.md#dripstone_caves), [Basalt Deltas](BIOMES.md#basalt_deltas)

1. A jagged skyline cuts into blue → Preserve narrow gaps between rock silhouettes during antialiasing.
2. Pale summits catch warm sunlight → Keep exposed stone close to its base hue under a slightly warm key.
3. Shaded faces turn steel gray → Let cool sky illumination dominate wherever the sun is blocked.
4. The deepest cleft stays dark at noon → Combine short contact shadows with broader sky occlusion.
5. A soft shadow crosses several crags → Project cloud cover across many blocks independently of terrain shadows.
6. Vertical fractures catch alternating light → Let supplied stone normals steer grazing highlights and diffuse response.
7. Fine rubble gathers on gentler slopes → Filter gravel texture gradually with distance to avoid sparkling scree.
8. Snow survives in isolated seams → Protect the small white patches from highlight clipping against bright rock.
9. Distant snow peaks fade blue on the left → Thin the haze at altitude while retaining long-range blue scattering.
10. Cumulus towers have gray undersides → Shade cloud interiors by light penetration beneath bright sunlit crowns.

<a id="ref-04"></a>

## 04 · Last light on the glacier

**Snow / Broken sunlight** · 500 × 700 · `9e3e37c6`

`#181B26` · `#2E2F37` · `#59585D` · `#AAA49E` · `#F4EEE9` · Accent `#AE7F51`

[Jagged Peaks](BIOMES.md#jagged_peaks), [Stony Peaks](BIOMES.md#stony_peaks), [Frozen Peaks](BIOMES.md#frozen_peaks), [Snowy Slopes](BIOMES.md#snowy_slopes)

1. Amber slivers pick out only a few ledges → Gate low-angle sunlight with rolling gaps in the cloud deck.
2. The main needle divides light from shadow → Preserve hard terrain occlusion within softer cloud shadows.
3. Blue-black rock retains layered detail → Raise only the darkest skylit values before display compression.
4. A bright snow chute cuts through shadow → Let snow return cool diffuse light onto adjacent stone.
5. Snow stripes follow narrow gullies → Keep thin bright surfaces distinct as distant material samples merge.
6. The glacier on the right approaches white → Roll off sunlit snow smoothly enough to retain surface relief.
7. Warm light grazes a rust-colored wall → Preserve local mineral color when direct light turns gold.
8. Cloud wisps cross the central ridge → Feather fog density at multiple heights with separate wind speeds.
9. Bright air opens behind one side of the peak → Bias cloud scattering toward the obscured sun.
10. A charcoal foreground anchors the scene → Keep nearby ground outside the dense distant veil.

<a id="ref-05"></a>

## 05 · Fire beneath charcoal

**Magma / Heat and crust** · 631 × 1024 · `ad5bd971`

`#141420` · `#403D44` · `#847A7E` · `#BEB2AE` · `#D1CCCD` · Accent `#DF4230`

[Nether Wastes](BIOMES.md#nether_wastes), [Basalt Deltas](BIOMES.md#basalt_deltas), [Crimson Forest](BIOMES.md#crimson_forest)

1. Most of the standing trunk remains charcoal → Confine emission to confirmed hot surfaces and preserve dark crust.
2. Incandescent red follows broken edges → Concentrate heat around irregular fracture boundaries in magma materials.
3. Thin orange rims surround deeper red cells → Map local heat to a graded ember palette.
4. Isolated pinholes glow through the shell → Scatter tiny hot openings within broad cool patches.
5. Gray bark still shows pits and grain → Retain rough surface detail when neighboring emissive seams brighten.
6. One hot strip runs down the flank → Stretch connected cracks along the dominant material axis.
7. Coals trace a broken line at ground level → Let nearby floor surfaces catch short-range orange spill.
8. A pale ash field surrounds the source → Keep cool mineral surfaces neutral beyond the firelight radius.
9. Distant ridges dissolve into beige smoke → Fade the far landscape through desaturated particulate haze.
10. The silhouette stays crisp beside the hottest rim → Limit bloom spread across high-contrast emission boundaries.

<a id="ref-06"></a>

## 06 · Embers at blue hour

**Embers / Local illumination** · 620 × 827 · `002a2503`

`#13151D` · `#252232` · `#333045` · `#515275` · `#BE949A` · Accent `#3677C0`

[Dark Forest](BIOMES.md#dark_forest), [Pale Garden](BIOMES.md#pale_garden), [Mushroom Fields](BIOMES.md#mushroom_fields), [Lush Caves](BIOMES.md#lush_caves), [Deep Dark](BIOMES.md#deep_dark), [Crimson Forest](BIOMES.md#crimson_forest), [Warped Forest](BIOMES.md#warped_forest), [Soul Sand Valley](BIOMES.md#soul_sand_valley)

1. The sky holds a deep cobalt blue → Retain cool twilight illumination around warm sources as exposure adapts.
2. Dark branches remain visible behind the glow → Preserve background silhouettes through thin illuminated smoke.
3. Large bark plates separate islands of heat → Break emissive masks into clusters divided by broad cold gaps.
4. Fine cracks cross the pink center → Layer thin luminous fissures inside the larger coal pattern.
5. A few cores approach yellow-white → Reserve peak brightness for a small fraction of each hot patch.
6. A violet halo hangs low on the right → Mix warm scattered light with cool ambient haze near the source.
7. A neighboring trunk catches a narrow highlight → Apply directional local lighting to nearby rough surfaces.
8. Bright strokes rise above the broken top → Give occasional embers upward drift and short fading tails.
9. Scattered sparks gather close to the roots → Fade slower particles toward ground contact without leaving persistent trails.
10. The unburned upper face stays blue-gray → Keep nearby emission from washing out the source material’s cool side.

<a id="ref-07"></a>

## 07 · Lava falling into the sea

**Lava falls / Steam** · 450 × 720 · `0c4e20b1`

`#060604` · `#36211F` · `#514355` · `#515E81` · `#F9BD99` · Accent `#F27242`

[Stony Shore](BIOMES.md#stony_shore), [Dripstone Caves](BIOMES.md#dripstone_caves), [Nether Wastes](BIOMES.md#nether_wastes), [Basalt Deltas](BIOMES.md#basalt_deltas)

1. The flow starts in a broad white lip → Give fresh exposed lava a luminous center with visible internal variation.
2. The fall narrows into long cords → Elongate hot channels along gravity on vertical lava faces.
3. Fine secondary threads flank the main fall → Vary channel widths and descent speeds across the sheet.
4. The cliff between streams stays nearly black → Keep cooled rock rough and its reflected glow localized.
5. Orange light gathers at the impact point → Concentrate warm spill where falling lava meets a visible surface.
6. Steam shines orange from below → Light contact vapor with nearby lava radiance where contact can be established.
7. Higher vapor fades into lavender gray → Reduce source influence with height as twilight skylight takes over.
8. A distant stretch of sea stays cool blue → Keep lava reflections confined to directions that see the source.
9. Tiny bright seams survive on the far cliff → Preserve average emissive energy as thin channels shrink below a pixel.
10. The dark near bank cuts across the plume → Clip distant steam against foreground depth to prevent light leaks.

<a id="ref-08"></a>

## 08 · A fountain of molten rock

**Lava fountains / Particle motion** · 426 × 640 · `57c52652`

`#0A080B` · `#141118` · `#8F3448` · `#496BB0` · `#6485BF` · Accent `#F05920`

[Nether Wastes](BIOMES.md#nether_wastes), [Basalt Deltas](BIOMES.md#basalt_deltas)

1. The vent is brightest near its throat → Concentrate peak emission where fresh lava breaks through crust.
2. A dense orange column breaks into separate fragments → Vary particle spacing with distance from a confirmed source.
3. The highest droplets are sparse and small → Thin the spray toward the top of a bounded arc.
4. Fragments spread sideways above the rim → Give bursts an initial lateral impulse followed by gravitational fall.
5. Cooler red flecks surround the orange core → Shift airborne embers toward darker red as they age.
6. Black clots interrupt the falling sheet → Advect irregular crust islands with the downhill flow.
7. Narrow veins braid down the left slope → Split and reconnect emissive channels across uneven lava surfaces.
8. A dark wall frames the right edge → Depth-test spray and glow against intervening basalt.
9. Cool blue haze separates the distant terrain → Contrast hot foreground light with a subdued cool background in volcanic scenes.
10. Deep reds remain saturated beside orange → Compress intense lava highlights while preserving differences between red and amber.

<a id="ref-09"></a>

## 09 · Inside a blue ice arch

**Ice / Transmission** · 1200 × 1600 · `178205dd`

`#0F3752` · `#115977` · `#2694BC` · `#6FCAEB` · `#C3EBF4` · Accent `#209EC8`

[Frozen Peaks](BIOMES.md#frozen_peaks), [Ice Spikes](BIOMES.md#ice_spikes), [Frozen River](BIOMES.md#frozen_river), [Snowy Beach](BIOMES.md#snowy_beach), [Deep Cold Ocean](BIOMES.md#deep_cold_ocean), [Frozen Ocean](BIOMES.md#frozen_ocean), [Deep Frozen Ocean](BIOMES.md#deep_frozen_ocean), [Lush Caves](BIOMES.md#lush_caves), [Dripstone Caves](BIOMES.md#dripstone_caves), [Warped Forest](BIOMES.md#warped_forest)

1. The outer lip appears nearly white → Scatter diffuse daylight through the frosted outer layer of ice.
2. Interior walls shift through saturated cyan → Attenuate red more rapidly along longer paths through clear ice.
3. The thick overhead arch turns navy → Reduce transmitted light as estimated ice thickness and shelter increase.
4. The distant opening illuminates one side → Let directional skylight affect the transmission through visible ice surfaces.
5. Several translucent bands overlap → Vary internal scattering in broad strata anchored to the ice.
6. Polished ridges carry slender white glints → Give clear patches a sharp grazing reflection.
7. Matte patches interrupt the sheen → Widen the specular response around cloudy inclusions.
8. The snow floor stays softly textured → Separate granular snow diffuse shading from glossy ice reflections.
9. A few fine vertical streaks catch light → Let isolated wet seams glint along the downward drainage direction.
10. The passage stays dark beside the bright exit → Limit exposure swings while moving between enclosure and daylight.

<a id="ref-10"></a>

## 10 · Sun through an iceberg

**Glaciers / Ice and water** · 500 × 749 · `072a0808`

`#013444` · `#205A6E` · `#4C8EA7` · `#AABED5` · `#DCE1E6` · Accent `#0499B2`

[Frozen Peaks](BIOMES.md#frozen_peaks), [Grove](BIOMES.md#grove), [Ice Spikes](BIOMES.md#ice_spikes), [Snowy Plains](BIOMES.md#snowy_plains), [Snowy Taiga](BIOMES.md#snowy_taiga), [Frozen River](BIOMES.md#frozen_river), [Snowy Beach](BIOMES.md#snowy_beach), [Cold Ocean](BIOMES.md#cold_ocean), [Frozen Ocean](BIOMES.md#frozen_ocean), [Deep Frozen Ocean](BIOMES.md#deep_frozen_ocean)

1. A chalky crown catches the sun → Favor broad frost scattering on exposed upper faces of packed ice.
2. A projecting lip glows pale blue → Increase transmitted skylight along thin backlit ice edges.
3. The central fissure turns intense turquoise → Deepen selective absorption along longer illuminated paths.
4. Shaded ice at water level approaches indigo → Reduce sky fill beneath overhangs and near recessed bases.
5. Granular specks glitter across the sunlit cap → Filter tiny frost highlights into a soft sheen with distance.
6. Adjacent facets carry different intensities → Keep geometry normals influential beneath fine ice texture.
7. A tiny dark bird punctuates the bright crest → Preserve small entity silhouettes through bloom and temporal resolve.
8. Dark teal water reflects the ice → Blend local ice reflections with cold sky where reflection confidence falls.
9. Short ripples fragment a pale vertical reflection → Apply fine surface normals while keeping sheltered swell small.
10. The pale sky stays distinct from the white rim → Retain blue sky chroma through bright highlight compression.

<a id="ref-11"></a>

## 11 · A sheltered coral lagoon

**Reefs / Optical depth** · 1062 × 1598 · `304b7aae`

`#043D43` · `#24767D` · `#74A1C3` · `#D1D0D1` · `#F2E6DB` · Accent `#01BBD2`

[Jungle](BIOMES.md#jungle), [Sparse Jungle](BIOMES.md#sparse_jungle), [Mangrove Swamp](BIOMES.md#mangrove_swamp), [Mushroom Fields](BIOMES.md#mushroom_fields), [Beach](BIOMES.md#beach), [Warm Ocean](BIOMES.md#warm_ocean), [Lukewarm Ocean](BIOMES.md#lukewarm_ocean), [Deep Lukewarm Ocean](BIOMES.md#deep_lukewarm_ocean), [Ocean](BIOMES.md#ocean)

1. A pale turquoise band follows the beach → Derive shallow-water color from visible sand and optical path length.
2. Water deepens abruptly outside the reef → Increase absorption as the bed drops away from the surface.
3. Dark coral patches show through clear water → Retain bed contrast beneath shallow refraction and weak surface glare.
4. The inner cove appears smoother than open water → Dampen large swells near sheltered shallow margins.
5. Fine silver texture covers the outer sea → Broaden distant glints as individual ripples become too small to resolve.
6. Peach light streaks across the left horizon → Align warm water highlights with the low sun and reflected sky.
7. The beach grades from cream to blush → Preserve pale sand texture under warm grazing light.
8. A dark seam runs under the limestone rim → Apply contact shade at rock and water intersections.
9. Olive vegetation tops the chalky cliff → Keep foliage saturation separate from strong turquoise water bounce.
10. Sea and sky meet in a soft blue band → Match distant ocean haze to horizon radiance across render distances.

<a id="ref-12"></a>

## 12 · The hanging lake

**Waterfalls / Elevation** · 720 × 1280 · `337e4dbf`

`#112D10` · `#365329` · `#546F42` · `#9EAD71` · `#F6FBFB` · Accent `#82A82F`

[Jungle](BIOMES.md#jungle), [Meadow](BIOMES.md#meadow), [Savanna Plateau](BIOMES.md#savanna_plateau), [River](BIOMES.md#river), [Lush Caves](BIOMES.md#lush_caves)

1. A dark green lake sits above bright slopes → Let deep sheltered water reflect the surrounding shaded ridges.
2. A thin white fall leaves the lip → Streak aerated water down vertical faces in the flow direction.
3. The fall breaks at rocky steps → Refresh turbulent foam where descending sheets meet an exposed ledge.
4. A pale fan spreads at the foot → Confine broken whitewater to the impact area and fade it downstream.
5. Sunny shoulders turn yellow-green → Let grazing sunlight warm exposed grass while retaining its underlying hue.
6. Deep mossy ravines stay cool → Reduce direct light in sheltered gullies and preserve cool sky bounce.
7. Wet cliffs show irregular green and gray patches → Vary moisture response separately on moss and bare stone.
8. The lowest forest forms a dark textured carpet → Preserve broad canopy shading as individual leaves become unresolved.
9. Snow flecks trace the high skyline → Retain the brightest distant snow details through aerial perspective.
10. Successive ridges recede into pale blue → Increase scattering across long valley views while keeping nearby slopes crisp.

<a id="ref-13"></a>

## 13 · Willows over still water

**Still water / Leaf transmission** · 1152 × 2048 · `a76147bc`

`#040403` · `#11110B` · `#373420` · `#756B3F` · `#C4AD55` · Accent `#CCAD37`

[Forest](BIOMES.md#forest), [Dark Forest](BIOMES.md#dark_forest), [Cherry Grove](BIOMES.md#cherry_grove), [Bamboo Jungle](BIOMES.md#bamboo_jungle), [Swamp](BIOMES.md#swamp), [Mangrove Swamp](BIOMES.md#mangrove_swamp), [River](BIOMES.md#river), [Frozen River](BIOMES.md#frozen_river), [Lukewarm Ocean](BIOMES.md#lukewarm_ocean), [Lush Caves](BIOMES.md#lush_caves), [Warped Forest](BIOMES.md#warped_forest)

1. Near willow strands hang in dense black curtains → Preserve narrow gaps in leaf coverage against bright haze.
2. Lower fronds glow honey yellow → Let low sunlight transmit through thin foliage toward the viewer.
3. Dark boughs cut through the luminous curtains → Exclude opaque wood from leaf transmission.
4. Olive mist fills the distant opening → Tint humid air with soft canopy bounce at river height.
5. A diagonal beam stops at the bridge → Test light visibility within the mist along the viewing ray.
6. The bridge arch stays readable in shade → Add restrained upward light from the sunlit river.
7. A tall gold reflection sits beneath the brightest tree → Carry reflected foliage color into sheltered water.
8. Fine horizontal ripples break the gold into strokes → Apply short, low waves across the reflected column.
9. The bank casts a nearly black mirror → Keep reflected near geometry dominant beneath overhanging trees.
10. Tiny birds interrupt a bright wake → Reject stale water history around moving silhouettes and their reflections.

<a id="ref-14"></a>

## 14 · Sun through the avenue

**Light shafts / Dappled shadows** · 641 × 1282 · `f7938130`

`#11160F` · `#292C1B` · `#47462F` · `#91804B` · `#E9D46D` · Accent `#E9D558`

[Grove](BIOMES.md#grove), [Windswept Forest](BIOMES.md#windswept_forest), [Forest](BIOMES.md#forest), [Birch Forest](BIOMES.md#birch_forest), [Old Growth Birch Forest](BIOMES.md#old_growth_birch_forest), [Dark Forest](BIOMES.md#dark_forest), [Flower Forest](BIOMES.md#flower_forest), [Taiga](BIOMES.md#taiga), [Old Growth Pine Taiga](BIOMES.md#old_growth_pine_taiga), [Jungle](BIOMES.md#jungle), [Sparse Jungle](BIOMES.md#sparse_jungle), [Bamboo Jungle](BIOMES.md#bamboo_jungle), [Plains](BIOMES.md#plains), [Sunflower Plains](BIOMES.md#sunflower_plains), [Savanna](BIOMES.md#savanna), [Wooded Badlands](BIOMES.md#wooded_badlands), [River](BIOMES.md#river)

1. Parallel shafts rake diagonally between trunks → Anchor volumetric lighting to the same sun direction as ground shadows.
2. The brightest rays start at canopy openings → Sample foliage coverage in the shadow map along each beam.
3. Dark gaps divide neighboring shafts → Preserve narrow occlusion boundaries when upsampling low resolution fog.
4. Grass at the tree line glows near gold → Favor forward scattering through sunlit blade tips.
5. Shadowed leaves remain deep olive overhead → Reduce sky fill with canopy closure while preserving green variation.
6. Each trunk anchors a long ribbon of shade → Keep contact shadows tight at the base and soften with distance.
7. Small leaf shadows stipple the sunlit road → Retain fine cutout detail in the nearest shadow cascade.
8. The path reflects muted tan light → Keep dry ground diffuse even beneath intense sun patches.
9. Successive trunks lose contrast toward the bend → Accumulate warm haze with actual distance through the grove.
10. The strongest glow pools low beside the path → Concentrate humid mist near ground level in still morning air.

<a id="ref-15"></a>

## 15 · Rain in the fjord

**Rain / Shoreline response** · 735 × 1104 · `3fe37f99`

`#070C06` · `#14281F` · `#344943` · `#7F8E8E` · `#BEC3C7` · Accent `#2D3A12`

[Jagged Peaks](BIOMES.md#jagged_peaks), [Windswept Forest](BIOMES.md#windswept_forest), [Taiga](BIOMES.md#taiga), [Snowy Taiga](BIOMES.md#snowy_taiga), [Old Growth Spruce Taiga](BIOMES.md#old_growth_spruce_taiga), [Mangrove Swamp](BIOMES.md#mangrove_swamp), [Snowy Beach](BIOMES.md#snowy_beach), [Stony Shore](BIOMES.md#stony_shore), [Ocean](BIOMES.md#ocean), [Deep Ocean](BIOMES.md#deep_ocean), [Cold Ocean](BIOMES.md#cold_ocean), [Deep Cold Ocean](BIOMES.md#deep_cold_ocean), [Frozen Ocean](BIOMES.md#frozen_ocean)

1. Mist wraps the mountain in separate horizontal bands → Vary cloud density by elevation with irregular windward gaps.
2. The summit dissolves into a bright ceiling → Blend high terrain into the same overcast layer seen overhead.
3. Near conifers read almost black against gray green distance → Preserve successive depth planes with cool rain haze.
4. Fine pale streaks show best against trees → Modulate rain visibility by background brightness and depth.
5. A narrow distant waterfall survives the mist → Preserve bright aerated flow on vertical water faces through downsampling.
6. The lake carries broken silver reflections → Broaden reflected overcast light with rain and wind roughness.
7. A single curling white seam approaches the stones → Focus intermittent foam where wave crests enter shallow water.
8. Rounded shoreline rocks catch sparse highlights → Darken wet stone diffusely and retain small sky glints on exposed ridges.
9. The grassy bank stays richly green → Let damp foliage keep its hue beneath the desaturated sky.
10. The inlet stays calmer in the distance → Fade fine ripple normals into roughness as their footprint shrinks.

<a id="ref-16"></a>

## 16 · Redwood cathedral

**Bark / Relative scale** · 1080 × 1348 · `1d4830a2`

`#310F05` · `#51200C` · `#623520` · `#99725F` · `#E4CBA7` · Accent `#B2662F`

[Forest](BIOMES.md#forest), [Old Growth Birch Forest](BIOMES.md#old_growth_birch_forest), [Cherry Grove](BIOMES.md#cherry_grove), [Old Growth Pine Taiga](BIOMES.md#old_growth_pine_taiga), [Old Growth Spruce Taiga](BIOMES.md#old_growth_spruce_taiga), [Bamboo Jungle](BIOMES.md#bamboo_jungle), [Crimson Forest](BIOMES.md#crimson_forest)

1. Towering trunks frame a tiny walker → Keep distant figures legible against the bright forest opening.
2. Long vertical grooves divide the bark → Align roughness and normal detail to each log’s grain direction.
3. Deep reddish wood dominates the shaded foreground → Carry warm bark bounce onto nearby surfaces with limited reach.
4. Narrow gold strips trace sunward trunk edges → Preserve grazing direct light along exposed bark relief.
5. Cool blue air separates distant trees → Accumulate skylit haze in the gaps between warm trunks.
6. Bright needles sparkle high in the opening → Filter canopy transmission over distance to prevent shimmering points.
7. The grove floor alternates between deep shade and bright patches → Match sunlight gaps to the overhead canopy.
8. Fallen logs sit firmly in soft litter → Add short contact shadows beneath horizontal wood against soil.
9. The nearest trunk retains detail beside dazzling daylight → Meter exposure across both shaded wood and the opening.
10. A pale veil hangs in upper sunlight → Reveal sparse airborne dust only where shafts cross the grove.

<a id="ref-17"></a>

## 17 · Moonrise over red mesas

**Moonrise / Terracotta** · 928 × 1232 · `bc045b96`

`#370B08` · `#521F1B` · `#813D35` · `#AC706D` · `#CE8879` · Accent `#BC3E19`

[Savanna Plateau](BIOMES.md#savanna_plateau), [Desert](BIOMES.md#desert), [Badlands](BIOMES.md#badlands), [Eroded Badlands](BIOMES.md#eroded_badlands), [Wooded Badlands](BIOMES.md#wooded_badlands)

1. Sunlit sandstone glows vermilion → Let warm grazing light reinforce terracotta reds without clipping texture.
2. Narrow vertical cuts stay deep maroon → Preserve cavity shading along cliff faces under strong side lighting.
3. Horizontal beds stripe the lower slopes → Respect mineral color bands across adjoining terracotta blocks.
4. The distant butte softens toward mauve → Increase fine dust scattering gradually across open badlands.
5. A pale moon hangs low between the towers → Attenuate lunar brightness and contrast through horizon haze.
6. Subtle lunar markings survive the pink sky → Retain surface variation across the lit disc after exposure.
7. The sky grades from salmon to smoky violet → Shift twilight scattering with altitude and solar depression.
8. Long dark clouds carry warm lower edges → Illuminate cloud undersides while leaving their dense centers cool.
9. Sparse scrub appears as isolated dark tufts → Keep dry plant silhouettes distinct against the red plain.
10. Foreground rock falls into muted rust shadow → Retain low light detail as direct sunlight retreats uphill.

<a id="ref-18"></a>

## 18 · Light in the slot canyon

**Color bounce / Canyon light** · 736 × 1308 · `c1805005`

`#240715` · `#411425` · `#61355B` · `#925579` · `#F8C4B6` · Accent `#C8644A`

[Badlands](BIOMES.md#badlands), [Eroded Badlands](BIOMES.md#eroded_badlands), [Wooded Badlands](BIOMES.md#wooded_badlands), [Soul Sand Valley](BIOMES.md#soul_sand_valley)

1. The near wall falls into wine colored shadow → Let reflected red light reach only nearby shaded stone.
2. Sun grazes the opposite wall in peach ribbons → Preserve narrow highlights on protruding rock faces.
3. Recesses alternate abruptly with glowing shelves → Tie highlight placement to terrain visibility and surface orientation.
4. Distant cliffs step back through violet haze → Favor cool skylight between walls screened from the sun.
5. A slim blue opening crowns the canyon → Constrain ambient sky contribution by the visible overhead gap.
6. Pale sediment at the bend shines nearly white → Compress the brightest diffuse tones while preserving granular texture.
7. Shade crosses the floor in a broad lavender curve → Blend cool sky fill with warm bounce at shadow boundaries.
8. A winding stream catches orange cliff reflections → Keep reflected wall color readable in narrow, shallow channels.
9. The stream darkens beneath the near wall → Reduce reflected sky energy where canyon walls obstruct it.
10. Small shrubs catch cool green highlights → Protect vegetation color from the surrounding red stone bounce.

<a id="ref-19"></a>

## 19 · Arches in suspended sand

**Dust / Atmospheric perspective** · 448 × 800 · `8a3b40f0`

`#5D381C` · `#78583B` · `#AA8C63` · `#D29C5C` · `#E7AC64` · Accent `#DC9A4E`

[Windswept Gravelly Hills](BIOMES.md#windswept_gravelly_hills), [Savanna](BIOMES.md#savanna), [Windswept Savanna](BIOMES.md#windswept_savanna), [Desert](BIOMES.md#desert), [Badlands](BIOMES.md#badlands), [Soul Sand Valley](BIOMES.md#soul_sand_valley)

1. Repeated arches fade one after another → Use distance dependent dust extinction to separate overlapping landmarks.
2. The far opening nearly merges with the sky → Converge terrain haze and horizon color under heavy dust.
3. The nearest arch has a dark underside → Preserve local rock occlusion even in bright scattered light.
4. Fine diagonal ridges trace the upper span → Filter oblique stone texture gradually as distance increases.
5. Warm sand lights shaded walls from below → Feed a soft ochre bounce into downward facing surfaces.
6. Narrow ripples cross the foreground sand → Add subtle wind aligned normal variation on exposed sand tops.
7. Long grooves break the smaller ripples → Combine broad drifting surface undulations with finer grain at different scales.
8. Light pools along the canyon floor → Let high openings shape diffuse sunlight through suspended dust.
9. Sparse stones punctuate the bright ground → Keep small contact shadows visible through the near dust layer.
10. The entire sky appears muted tan → Suppress blue skylight progressively as airborne sand thickens during storms.

<a id="ref-20"></a>

## 20 · Coastal sentinels at sunset

**Grass / Grazing sunlight** · 1000 × 1500 · `d36d134a`

`#251A16` · `#434519` · `#8C696E` · `#D39A8D` · `#FDE0C2` · Accent `#CD9418`

[Windswept Hills](BIOMES.md#windswept_hills), [Snowy Plains](BIOMES.md#snowy_plains), [Birch Forest](BIOMES.md#birch_forest), [Flower Forest](BIOMES.md#flower_forest), [Sparse Jungle](BIOMES.md#sparse_jungle), [Plains](BIOMES.md#plains), [Sunflower Plains](BIOMES.md#sunflower_plains), [Savanna](BIOMES.md#savanna), [Savanna Plateau](BIOMES.md#savanna_plateau), [Windswept Savanna](BIOMES.md#windswept_savanna), [Beach](BIOMES.md#beach), [Warm Ocean](BIOMES.md#warm_ocean)

1. Two massive stone silhouettes stand against pastel clouds → Preserve clean skyline edges through temporal filtering.
2. A narrow orange rim traces each sunward face → Keep grazing sunlight directional on dark stone.
3. Tiny pale flecks interrupt rough surfaces → Retain mineral variation in shaded stone through the film curve.
4. The plinths sit heavily on the turf → Strengthen close contact shading beneath stone foundations.
5. Long shadows cross the grass toward the viewer → Keep distant shadow coverage continuous at low solar angles.
6. Raking light picks out small grassy rises → Use terrain normals to shape warm highlights across open plains.
7. Shaded pasture stays a muted green → Separate cool diffuse skylight from amber direct illumination.
8. A thin slate ocean meets the land → Preserve a calm, cool horizon beneath the warm sky.
9. Coral cloud streaks leave patches of blue → Vary sunset color with cloud thickness and illumination direction.
10. The brightest horizon lies off to one side → Concentrate the warm atmospheric aureole around the setting sun.

<a id="ref-21"></a>

## 21 · Transparent source

**No scene / Validation only** · 300 × 150 · `1aca3a54`

**No scene.** All RGBA channels are zero across 300 × 150 pixels. The following tests are proposed checks, independent of the missing image.

1. Empty input → Verify that the reference viewer identifies missing pixels before palette analysis.
2. Zero alpha → Check that a fully transparent layer changes no destination colors.
3. Cutout leaves in front of sky → Compare empty texels with untouched sky at the same exposure.
4. Transparent sprite over water → Reject reflections sourced from discarded fragments.
5. An empty frame after a bright one → Clear residual bloom and prevent a ghost of the previous scene.
6. A particle disappears against a wall → Restore the current wall color on the first uncovered frame.
7. Two backgrounds behind one clear layer → Compare black and white cases for dark fringes at partial coverage.
8. No valid meter samples → Hold a bounded exposure until valid scene luminance returns.
9. A dimension changes during a fade → Invalidate history before shading the destination.
10. A transparent overlay crosses a lamp → Preserve the lamp’s radiance wherever the overlay contributes nothing.

<a id="ref-22"></a>

## 22 · Thunderheads over the bay

**Storm clouds / Water reflections** · 564 × 705 · `ecdcf457`

`#100C09` · `#27212F` · `#3E3747` · `#827383` · `#F0E0E8` · Accent `#8F6730`

[Stony Shore](BIOMES.md#stony_shore), [Ocean](BIOMES.md#ocean), [Deep Ocean](BIOMES.md#deep_ocean), [Cold Ocean](BIOMES.md#cold_ocean)

1. Large dark cloud lobes overlap → Build storm depth with self shadowing inside the lower cloud deck.
2. Violet light escapes through cloud cavities → Let a strike illuminate nearby vapor through varying optical thickness.
3. White channels sit inside lavender halos → Keep bolt cores narrow and scatter their light locally through rain.
4. Hairline forks leave the dominant channels → Taper side branches with distance from the main discharge.
5. Bolts gather beneath one cloud bank → Cluster possible strike origins beneath active storm cells.
6. Many paths share the same photograph → Reserve accumulated bolt trails for a still capture mode.
7. Pale vertical streaks repeat across the bay → Reflect the same strike positions through rough water normals.
8. A dark headland interrupts the bright sea → Clip reflected lightning at the shoreline using scene depth.
9. Amber coastal lights survive the storm → Keep local lamp colors stable during storm exposure changes.
10. The upper sky stays dark beyond the strikes → Bound each glow spatially and ease its intensity down smoothly.

<a id="ref-23"></a>

## 23 · Lightning across the skyline

**Branching lightning / City lights** · 1079 × 720 · `b876c892`

`#29232F` · `#414068` · `#514F77` · `#8782AE` · `#E6E2FF` · Accent `#73698D`

[Plains](BIOMES.md#plains), [Ocean](BIOMES.md#ocean)

1. Thin leaders travel sideways across the cloud ceiling → Allow branching within clouds before a channel descends.
2. Bright vertical trunks dominate finer forks → Allocate most discharge brightness to a few connected paths.
3. Jagged bends occur at multiple scales → Subdivide a stable path with progressively smaller offsets.
4. Adjacent channels leave broad empty pockets → Space storm activity unevenly across the horizon.
5. A diffuse violet wash sits behind the branches → Add a soft rain veil around illuminated cloud regions.
6. Fine forks fade before touching ground → Let secondary branches lose energy and terminate in air.
7. Several channels vanish behind low hills → Depth test distant strikes against the terrain skyline.
8. A few bright endpoints reach below the ridge → Reserve nearby ground contact lighting for located strike events.
9. Tiny city windows remain distinct beneath the display → Limit bloom spread so nearby emissive details stay separate.
10. Overlapping traces fill the panorama → Offer a static composite of past paths with rapid flashes disabled.

<a id="ref-24"></a>

## 24 · Blue flowers below the glacier

**Flowers / Distance filtering** · 564 × 1001 · `4b531818`

`#081C4B` · `#22406C` · `#3A5A87` · `#7994BD` · `#FEFFFF` · Accent `#6EA7F6`

[Snowy Slopes](BIOMES.md#snowy_slopes), [Snowy Plains](BIOMES.md#snowy_plains), [Flower Forest](BIOMES.md#flower_forest), [Cherry Grove](BIOMES.md#cherry_grove), [Mushroom Fields](BIOMES.md#mushroom_fields), [Plains](BIOMES.md#plains), [Sunflower Plains](BIOMES.md#sunflower_plains), [Meadow](BIOMES.md#meadow)

1. Dense violet blooms cover the foreground → Preserve saturated flower colors under bright mountain daylight.
2. Green leaves show through irregular gaps → Keep foliage tint separate from flower heads and stems.
3. Individual blossoms carry tiny pale tips → Retain petal highlights without turning whole clusters white.
4. Slender upright stems remain visible nearby → Anchor vegetation motion at the base and bend the upper stalk.
5. The distant meadow becomes a continuous blue band → Preserve flower coverage and average color across texture mip levels.
6. Dark wooded slopes frame the field → Keep tree shade cooler and denser than sunlit meadow greens.
7. Exposed peaks rise in steel blue shadow → Increase cool sky fill over high rock outside direct sun.
8. Snow traces narrow channels between ridges → Preserve fine snow boundaries and their contrast against rock.
9. White cloud banks brush the summit → Intersect the cloud layer with the highest terrain at changing elevations.
10. The brightest snow and clouds coexist with deep blue petals → Protect both highlight texture and saturated midtones during exposure.

<a id="ref-25"></a>

## 25 · Luminous tide

**Night surf / Disturbance** · 1170 × 1972 · `b8429201`

`#010102` · `#161013` · `#221D22` · `#453F48` · `#D4E6F8` · Accent `#3F88CB`

[Swamp](BIOMES.md#swamp), [Beach](BIOMES.md#beach), [Warm Ocean](BIOMES.md#warm_ocean), [Lukewarm Ocean](BIOMES.md#lukewarm_ocean), [Deep Lukewarm Ocean](BIOMES.md#deep_lukewarm_ocean)

1. Blue light follows the curling waterline → Drive optional warm-ocean bioluminescence from shallow breaking foam.
2. The leading lip turns nearly white → Reserve the hottest emission for freshly compressed crests.
3. Parallel blue streaks trail each breaker → Stretch fading light along the local direction of wash.
4. Specks scatter beyond the continuous ribbon → Seed intermittent flecks in wet sand near recent runup.
5. Sand between glowing traces stays brown → Limit reflected blue to damp facets facing the surf.
6. Open water disappears into darkness → Suppress glow in undisturbed deep water, even beneath a luminous sky.
7. Palm fronds cut intricate black shapes → Retain foliage coverage against the brightest horizon haze.
8. One shore glows more than the other → Concentrate scattered light around the low celestial source.
9. Stars thin behind a smoky band → Attenuate individual stars through directional cloud transmittance.
10. A distant white point survives the darkness → Protect small practical lights from exposure changes during a breaker.

<a id="ref-26"></a>

## 26 · A river of stars

**Stars / Dust lanes** · 650 × 1155 · `db38331f`

`#01040D` · `#030710` · `#060A13` · `#111824` · `#394557` · Accent `#334359`

[Pale Garden](BIOMES.md#pale_garden), [Deep Ocean](BIOMES.md#deep_ocean), [Deep Frozen Ocean](BIOMES.md#deep_frozen_ocean), [Deep Dark](BIOMES.md#deep_dark), [The Void](BIOMES.md#the_void), [Small End Islands](BIOMES.md#small_end_islands)

1. A broad stellar band bends across the frame → Anchor the Milky Way to a rotating celestial plane.
2. Star counts climb within the band → Bias point density using the galaxy’s large-scale brightness.
3. Some patches stay remarkably empty → Preserve wide stretches of near-black sky between clusters.
4. Dark lanes cut through luminous clouds → Apply irregular dust absorption to both distant stars and diffuse glow.
5. Blue-gray clouds swell into uneven knots → Vary the width and intensity of the galactic core.
6. Most stars barely resolve → Integrate tiny points over the pixel footprint to prevent shimmer.
7. A few pinpoints greatly outshine their neighbors → Use a steep brightness distribution with rare bright outliers.
8. Star colors vary subtly around white → Mix restrained warm and cool stellar temperatures.
9. Only the strongest points have soft skirts → Limit optical bloom to high radiance and small angular radii.
10. Luminous patches show structure between individual stars → Preserve diffuse galactic light when fine points become unresolved.

<a id="ref-27"></a>

## 27 · The inhabited nightside

**Planetary limb / Nightside** · 1111 × 2160 · `98ef5877`

`#03040D` · `#030917` · `#08132C` · `#223C63` · `#7298BF` · Accent `#3262AA`

[The End](BIOMES.md#the_end), [End Midlands](BIOMES.md#end_midlands), [Small End Islands](BIOMES.md#small_end_islands)

1. The planetary edge arcs through almost the entire view → Let the End’s distant Overworld fill a broad angular span.
2. A hairline of pale blue defines the limb → Concentrate atmospheric brightness along grazing rays.
3. Cobalt fades outward into black → Give the outer atmosphere a softer falloff than the inner rim.
4. Blue haze extends farther over the surface → Attenuate terrain contrast along long slant paths.
5. Cool ridges remain visible on the dark side → Use dim directional fill to reveal broad surface relief.
6. Warm lights gather in irregular islands → Cluster optional settlement lights inside a procedural land mask.
7. Thin gold threads connect larger knots → Add sparse branching links that fade with viewing distance.
8. Huge areas contain no lights → Leave oceans and most inland regions unlit.
9. Light concentrations soften beneath pale streaks → Pass ground emission through a separate moving cloud layer.
10. The star field stops cleanly at the rim → Test celestial occlusion against both rounded cubes and spheres.

<a id="ref-28"></a>

## 28 · Silver filaments

**Nebula / Negative space** · 720 × 1280 · `44f933af`

`#000101` · `#02070A` · `#0D151B` · `#31393F` · `#A9A19E` · Accent `#3A4554`

[Deep Dark](BIOMES.md#deep_dark), [Warped Forest](BIOMES.md#warped_forest), [End Barrens](BIOMES.md#end_barrens), [Small End Islands](BIOMES.md#small_end_islands)

1. A luminous plume curls into a hook → Bend the End nebula around a few broad directional eddies.
2. Fine white filaments trace its outer curve → Stretch density detail along the local flow.
3. A dark cavity separates two bright folds → Carve absorbing pockets into the luminous structure.
4. Pale knots gather where strands converge → Concentrate emission at intersections of compressed filaments.
5. A muted gold heart breaks the silver palette → Warm only the densest few knots.
6. Blue wisps fray into empty space → Cool and soften low-density edges without brightening the surrounding void.
7. A bright point anchors the upper curl → Place a rare dominant star near one filament tip.
8. Sparse points float within the central hollow → Keep foreground stars independent of distant dust absorption.
9. Several smaller swirls echo the main bend → Nest limited secondary curls at different scales and angles.
10. Large dark margins frame the plume → Reserve quiet sky around the End’s principal planet and rings.

<a id="ref-29"></a>

## 29 · Weather from orbit

**Cloud bands / Vorticity** · 1200 × 2133 · `fa85ea87`

`#1A1418` · `#182837` · `#353F4C` · `#7B7980` · `#B9ADA8` · Accent `#743C1C`

[Deep Lukewarm Ocean](BIOMES.md#deep_lukewarm_ocean), [Deep Cold Ocean](BIOMES.md#deep_cold_ocean), [End Highlands](BIOMES.md#end_highlands)

1. Cloud streets curl around a dark basin → Warp the distant Overworld’s cloud field about a broad storm center.
2. The center opens onto deep blue water → Keep a broken low-coverage pocket within the circulation.
3. One side carries a much thicker cloud bank → Modulate storm coverage by sector around the center.
4. Small cloud beads follow long arcs → Break curved bands into separate cells with shared flow direction.
5. Narrow blue channels divide adjacent bands → Preserve clear gaps when filtering distant cloud detail.
6. A smooth veil crosses the lower spiral → Drift a thin upper layer over denser low clouds.
7. Lit cloud tops have dark blue flanks → Offset a soft shadow sample toward the light.
8. Rows compress toward the planetary edge → Filter cloud streets using the projected surface footprint.
9. A dark panel catches a copper rim → Let low sunlight graze raised foreground edges against bright clouds.
10. A fine lattice remains legible over white → Check thin block silhouettes against the brightest cloud deck.

<a id="ref-30"></a>

## 30 · A storm larger than a moon

**Gas giant / Satellite** · 675 × 1200 · `60e91b6d`

`#000000` · `#71605A` · `#9F9390` · `#C7BDBE` · `#F2E7EA` · Accent `#B26E5E`

[The End](BIOMES.md#the_end), [End Highlands](BIOMES.md#end_highlands)

1. A rust-colored oval dominates one latitude → Embed a persistent elliptical vortex in the End giant’s bands.
2. Cream currents turn around the oval → Deflect zonal flow tangentially around the storm boundary.
3. The storm center is darker and ragged → Shade a turbulent inner pocket inside the smoother outer circulation.
4. White threads curl into smaller eddies → Spawn secondary swirls along high-shear band boundaries.
5. Warm belts give way to cool turquoise → Vary cloud chemistry colors gradually with planetary latitude.
6. Narrow dark seams interrupt broad pale bands → Layer fine absorption streaks over slower changes in cloud albedo.
7. The small moon overlaps the giant → Resolve moon and planet intersections in depth order.
8. A sharp terminator divides the moon → Light both bodies from the same distant source.
9. Pitted relief catches light near the terminator → Modulate the lunar normal with shallow crater rims.
10. The giant’s bright edge meets pure darkness → Keep limb coverage smooth across sphere and rounded-cube projections.

<a id="ref-31"></a>

## 31 · A ribbon of sunrise

**Atmospheric rim / Silhouette** · 720 × 1280 · `ab3f25bc`

`#010006` · `#010101` · `#010101` · `#4793C8` · `#FBFEFE` · Accent `#D7742A`

[Ice Spikes](BIOMES.md#ice_spikes), [The Void](BIOMES.md#the_void), [Soul Sand Valley](BIOMES.md#soul_sand_valley), [End Midlands](BIOMES.md#end_midlands), [End Barrens](BIOMES.md#end_barrens)

1. A narrow orange line borders space → Confine warm extinction color to the sunlit tangent of the atmosphere.
2. A darker seam runs through the orange → Layer a thin absorbing stratum inside the luminous edge.
3. Orange gives way to a brilliant white strip → Build a compact high-radiance transition below the warm fringe.
4. Cyan occupies a much broader zone → Give the cooler inner scattering layer a longer falloff.
5. Blue deepens gradually into midnight → Dither the final gradient after tone mapping to suppress bands.
6. The upper void stays almost perfectly black → Restrict atmospheric glow to rays crossing the shell.
7. The horizon cuts diagonally across the image → Derive layer orientation from the planetary surface normal.
8. The bright ribbon varies in width → Respect changes in optical path around the illuminated limb.
9. A tiny silhouette interrupts the brightest region → Test distant island edges against extreme backlighting.
10. The silhouette retains sharp wing tips → Reject bright temporal history where foreground geometry enters the limb.

<a id="ref-32"></a>

## 32 · Ice-white rings

**Ring structure / Antialiasing** · 1108 × 1600 · `0dc397e3`

`#010914` · `#022850` · `#7AA5CF` · `#C4E1F7` · `#E7F8FF` · Accent `#4E7FAA`

[The End](BIOMES.md#the_end), [Small End Islands](BIOMES.md#small_end_islands)

1. Sweeping pale arcs fill most of the sky → Offer an End composition with a broad, steeply inclined ring plane.
2. Fine dark grooves alternate with bright ice → Sample a radial opacity profile with multiple scales of gaps.
3. Some gaps span entire families of grooves → Preserve broad divisions as fine bands merge at distance.
4. Lines crowd together toward the lower edge → Integrate ring density over each pixel’s projected radial span.
5. Blue shadows interrupt near-white bands → Tint dense and translucent regions with different scattering colors.
6. A dark planet cuts across the rings → Compare surface depth with the ring plane before shading.
7. A dim little moon sits beyond the arc → Separate satellite size and orbital inclination from ring orientation.
8. Scattered pinlights trace a dark surface → Let sparse nightside emission survive bright ring exposure.
9. A warm orange core stands against icy blue → Preserve warm block-light hues beneath cool celestial illumination.
10. Thin dark projections cross the stripes → Stress-test fences and chorus branches while panning across the rings.

<a id="ref-33"></a>

## 33 · The rising arc

**Ring depth / Terrain light** · 394 × 700 · `cc904da8`

`#010409` · `#0E171C` · `#1B2E33` · `#32585E` · `#7EB2AE` · Accent `#1D5C70`

[End Midlands](BIOMES.md#end_midlands), [End Barrens](BIOMES.md#end_barrens)

1. A teal ring wall rises from the horizon → Tilt the ring plane so its apparent arc climbs steeply.
2. The far tip dissolves into darkness → Reduce scattered light on the side facing away from illumination.
3. Stars remain visible through thin bands → Composite background radiance through the ring’s local optical depth.
4. A broad dark division splits the arc → Reserve one unmistakable gap in the radial density pattern.
5. The lower edge flares to pale mint → Concentrate forward scattering near the low light source.
6. A tiny gold point sits beside the rings → Keep the distant sun compact against translucent dust.
7. A black moon has a bright crescent → Light the grazing edge while preserving a dark interior.
8. A smaller disk interrupts the galactic band → Mask diffuse nebula light wherever a satellite blocks it.
9. Nearby ridges catch thin silver highlights → Direct weak ring light onto upward-facing End stone.
10. Dark hollows separate the ridges → Occlude celestial fill in sheltered terrain to retain the relief.

<a id="ref-34"></a>

## 34 · Daylight over the rings

**Orbital haze / Daylight** · 736 × 1288 · `6212c2b1`

`#161928` · `#394C6B` · `#536686` · `#7A92B3` · `#B9C9E4` · Accent `#729ACC`

[End Highlands](BIOMES.md#end_highlands), [End Midlands](BIOMES.md#end_midlands)

1. A huge blue world extends beyond the frame → Allow a close planetary composition with a cropped silhouette.
2. A thin electric rim outlines the upper edge → Sharpen the lit atmospheric fringe above the haze.
3. Lower portions fade into pale air → Apply local atmospheric attenuation after assembling the celestial background.
4. Delicate peach arcs cross blue sky → Reduce ring contrast under bright ambient scattering.
5. A wide shadow sweeps across the rings → Trace the light path from ring samples against the planet.
6. Faint stars survive only high overhead → Scale star visibility by local sky radiance.
7. White cloud banks obscure the lower planet → Composite foreground cloud transmission across all celestial layers together.
8. Small distant silhouettes soften before nearby ones → Use view distance to separate airborne entities from far terrain.
9. Pink mineral streaks cross a cold basin → Preserve warm albedo accents under blue ambient light.
10. Dark near cliffs frame a luminous plain → Keep foreground occlusion strong as distant haze increases.

<a id="ref-35"></a>

## 35 · Worlds above cloud towers

**Companions / Cloud relief** · 564 × 1083 · `9970b4f3`

`#040E14` · `#111B24` · `#273646` · `#8F8E8E` · `#E2DAD6` · Accent `#284363`

[The End](BIOMES.md#the_end), [End Highlands](BIOMES.md#end_highlands)

1. Three worlds occupy distinctly different scales → Stage one dominant body, a smaller companion and a remote moon.
2. Their illuminated edges face the same direction → Derive each phase from a shared light vector.
3. The largest world shows mottled gray land → Blend continental shapes with smaller broken patches of surface relief.
4. The upper companion carries soft curved bands → Give secondary bodies simpler, lower-contrast atmospheres.
5. Distant space contains few bright stars → Lower stellar prominence near the illuminated cloud horizon.
6. A blue veil covers the planet’s lower half → Blend limb color into the local aerial perspective.
7. Bright towers rise above the cloud deck → Concentrate vertical growth in widely spaced convective cells.
8. Deep cool gaps separate white crowns → Accumulate cloud self-shadow while retaining soft skylight between lobes.
9. Dark airborne shapes catch narrow white highlights → Constrain grazing specular highlights by material roughness.
10. Small blue lights remain distinct above bright clouds → Limit emissive bloom spill across high-contrast silhouettes.

<a id="ref-36"></a>

## 36 · Towers beneath a broken moon

**Celestial scale / Haze** · 1080 × 1920 · `9acaf13d`

`#010101` · `#07060C` · `#272226` · `#605758` · `#D3DFE3` · Accent `#326073`

[The End](BIOMES.md#the_end), [Small End Islands](BIOMES.md#small_end_islands)

1. A dark gray world hangs low above the horizon → Frame the End’s outer islands against a low companion.
2. Its bright rim fades around one side → Vary atmospheric edge brightness with the incident light angle.
3. Bright fragments form a loose horizontal belt → Scatter optional rocky debris through a narrow orbital plane.
4. Some fragments cross the planetary face → Depth-sort nearby debris against the planet and distant dust.
5. A faint brown stellar band spans the black sky → Keep diffuse galactic color subdued behind orbital debris.
6. A white horizon burns brightest at one end → Tie horizon radiance to the distant sun’s azimuth.
7. A thin cyan line separates light from space → Preserve a cool transition above the white scattering peak.
8. Tall spires emerge from a low tawny layer → Concentrate haze below the tops of End city towers.
9. Warm pinpoints cluster along dark ground → Retain spatially distinct light sources beneath the haze.
10. Far towers fade into luminous air → Check that distant structures lose contrast smoothly without silhouette halos.

<a id="ref-37"></a>

## 37 · Flight over dry canyons

**Distant terrain / Relief** · 600 × 1075 · `c2790d02`

`#292B30` · `#625951` · `#9A9289` · `#B5C5D2` · `#D7DEE4` · Accent `#CCAE76`

[Stony Peaks](BIOMES.md#stony_peaks), [Windswept Gravelly Hills](BIOMES.md#windswept_gravelly_hills), [Desert](BIOMES.md#desert), [Eroded Badlands](BIOMES.md#eroded_badlands), [End Barrens](BIOMES.md#end_barrens)

1. Near ridges have knife-sharp boundaries → Preserve terrain edge contrast at short viewing distances.
2. Receding plateaus fade in distinct steps → Increase dry-air scattering progressively across successive ridgelines.
3. The far horizon nearly merges with pale sky → Match distant terrain fog to directional sky color.
4. Buff ridges face a hard pale sun → Keep exposed sandstone warm under neutral midday light.
5. Ravines hold cool slate shadows → Weight indirect sky illumination by visible sky and valley shelter.
6. Thin strata run across fractured slopes → Preserve horizontal rock layers through oblique texture filtering.
7. Pale winding channels cross darker outcrops → Keep subtle ground albedo differences visible from high altitude.
8. Yellow foreground panels stand clear of gray terrain → Preserve saturated nearby materials during altitude-driven haze changes.
9. Engine recesses remain dark beside bright metal → Apply local occlusion to cavities while retaining exposed specular edges.
10. Small blue plumes soften into daylight → Taper bright particle emission with distance and atmospheric transmission.
