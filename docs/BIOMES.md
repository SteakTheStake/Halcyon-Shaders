# Halcyon Native · Biome directions

[Environment master plan](ENVIRONMENTS.md) · [Visual reference atlas](REFERENCE_ATLAS.md) · [Renderer roadmap](ROADMAP.md)

All 65 entries match the local Minecraft Java 1.21.11 vanilla biome registry. Each row proposes an appearance and a way to test it. The Void is grouped with the Overworld for navigation and inherits the active dimension as a fallback. Climate selection and local material support require verification before implementation.

[Mountains and ice](#group-1) · [Woods and wetlands](#group-2) · [Grassland and dry country](#group-3) · [Coasts and water](#group-4) · [Caves and fallback](#group-5) · [Heat and ash](#group-6) · [Islands and orbit](#group-7)

<a id="group-1"></a>

## Overworld · Mountains and ice

| Biome and sources | Light and atmosphere | Surface and motion | Review shot |
| --- | --- | --- | --- |
| <a id="jagged_peaks"></a>`jagged_peaks`<br>[01](REFERENCE_ATLAS.md#ref-01) · [04](REFERENCE_ATLAS.md#ref-04) · [15](REFERENCE_ATLAS.md#ref-15) | A lifted cloud belt cuts the crags in two. Sun reaches the needle above the mist. | Wet rock catches short glints on exposed ledges. | Climb through the belt and recover the same summit. |
| <a id="stony_peaks"></a>`stony_peaks`<br>[03](REFERENCE_ATLAS.md#ref-03) · [04](REFERENCE_ATLAS.md#ref-04) · [37](REFERENCE_ATLAS.md#ref-37) | Clear blue skylight reaches deep cracks between warm, chalky faces. | Keep fractured stone sharp nearby and merge scree into broad values at range. | Track a moving cloud shadow across two spurs. |
| <a id="frozen_peaks"></a>`frozen_peaks`<br>[04](REFERENCE_ATLAS.md#ref-04) · [09](REFERENCE_ATLAS.md#ref-09) · [10](REFERENCE_ATLAS.md#ref-10) | Honey light grazes the snow above blue chasms. | Give snow a soft diffuse shoulder and ice a narrow wet reflection. | Read a snow pocket inside a bright slope. |
| <a id="snowy_slopes"></a>`snowy_slopes`<br>[03](REFERENCE_ATLAS.md#ref-03) · [04](REFERENCE_ATLAS.md#ref-04) · [24](REFERENCE_ATLAS.md#ref-24) | Snow bounces cool fill onto sheltered faces below the treeline. | Break distant sparkle into a calm sheen. Tracks and steps retain relief. | Pan downslope without glitter crawling. |
| <a id="grove"></a>`grove`<br>[02](REFERENCE_ATLAS.md#ref-02) · [10](REFERENCE_ATLAS.md#ref-10) · [14](REFERENCE_ATLAS.md#ref-14) | Pale light bounces from snow into dark spruce skirts. | Let patchy frost catch tips where skylight reaches. Keep trunks matte. | Walk from a white clearing under branches. |
| <a id="windswept_hills"></a>`windswept_hills`<br>[01](REFERENCE_ATLAS.md#ref-01) · [03](REFERENCE_ATLAS.md#ref-03) · [20](REFERENCE_ATLAS.md#ref-20) | Fast cloud gaps pick out isolated ridges. A pale saddle sits behind. | Tie grass gusts to the moving cloud direction. | Hold two ridges while a shadow crosses one. |
| <a id="windswept_gravelly_hills"></a>`windswept_gravelly_hills`<br>[03](REFERENCE_ATLAS.md#ref-03) · [19](REFERENCE_ATLAS.md#ref-19) · [37](REFERENCE_ATLAS.md#ref-37) | Silver distance separates pale gravel from slate shade. | Restrict rough bright grains to resolved top faces. | Fly from gravel scale to a full ridge. |
| <a id="windswept_forest"></a>`windswept_forest`<br>[02](REFERENCE_ATLAS.md#ref-02) · [14](REFERENCE_ATLAS.md#ref-14) · [15](REFERENCE_ATLAS.md#ref-15) | Ragged bands of vapor pass behind a sharp pine skyline. | Let treetops take the gust first and damp motion under cover. | Pan across a misty notch through branches. |
| <a id="ice_spikes"></a>`ice_spikes`<br>[09](REFERENCE_ATLAS.md#ref-09) · [10](REFERENCE_ATLAS.md#ref-10) · [31](REFERENCE_ATLAS.md#ref-31) | Light leaks through thin cyan edges above a dark blue base. | Frost obscures internal detail on caps. Clear facets carry small glints. | Orbit a spire with the sun behind it. |
| <a id="snowy_plains"></a>`snowy_plains`<br>[10](REFERENCE_ATLAS.md#ref-10) · [20](REFERENCE_ATLAS.md#ref-20) · [24](REFERENCE_ATLAS.md#ref-24) | Broad blue shadows cross a nearly white field under soft sky. | Vary fine snow roughness with wind exposure. Preserve each step at dusk. | Follow a long fence shadow into flat light. |

<a id="group-2"></a>

## Overworld · Woods and wetlands

| Biome and sources | Light and atmosphere | Surface and motion | Review shot |
| --- | --- | --- | --- |
| <a id="forest"></a>`forest`<br>[13](REFERENCE_ATLAS.md#ref-13) · [14](REFERENCE_ATLAS.md#ref-14) · [16](REFERENCE_ATLAS.md#ref-16) | Gold shafts fade into green shade between distinct trunk silhouettes. | Leaf transmission opens at backlight. Roots keep tight contact shade. | Follow a sun patch across a path. |
| <a id="birch_forest"></a>`birch_forest`<br>[02](REFERENCE_ATLAS.md#ref-02) · [14](REFERENCE_ATLAS.md#ref-14) · [20](REFERENCE_ATLAS.md#ref-20) | High diffuse fill under a light canopy keeps the understory open. | Protect pale bark markings when direct sun hits them. | Compare a birch trunk to a white block. |
| <a id="old_growth_birch_forest"></a>`old_growth_birch_forest`<br>[02](REFERENCE_ATLAS.md#ref-02) · [14](REFERENCE_ATLAS.md#ref-14) · [16](REFERENCE_ATLAS.md#ref-16) | A deeper cool corridor divides tall, bright trunks. | Keep upper leaf clusters luminous and the base rough and shaded. | Tilt from roots to crown without an exposure jump. |
| <a id="dark_forest"></a>`dark_forest`<br>[06](REFERENCE_ATLAS.md#ref-06) · [13](REFERENCE_ATLAS.md#ref-13) · [14](REFERENCE_ATLAS.md#ref-14) | Heavy occlusion frames a few narrow gold openings. | Trace lamp falloff on trunks and large caps. Keep isolated lit leaves. | Close the gap above one pool of light. |
| <a id="pale_garden"></a>`pale_garden`<br>[02](REFERENCE_ATLAS.md#ref-02) · [06](REFERENCE_ATLAS.md#ref-06) · [26](REFERENCE_ATLAS.md#ref-26) | Pearl haze hangs between gray trees. Shadows fall toward muted indigo. | Keep pale moss fibrous and dark branches thin. Preserve small warm emitters. | Find a single light at blue hour. |
| <a id="flower_forest"></a>`flower_forest`<br>[14](REFERENCE_ATLAS.md#ref-14) · [20](REFERENCE_ATLAS.md#ref-20) · [24](REFERENCE_ATLAS.md#ref-24) | Small canopy breaks spotlight clusters against shaded green. | Preserve flower hues and soften distant detail by coverage. | Walk past a flower bed into the shade. |
| <a id="cherry_grove"></a>`cherry_grove`<br>[13](REFERENCE_ATLAS.md#ref-13) · [16](REFERENCE_ATLAS.md#ref-16) · [24](REFERENCE_ATLAS.md#ref-24) | Pink crowns glow in low sun above cool, dark bark. | Keep petal scatter local to the canopy. Falling petals pick up the same light. | Check neutral snow beyond a flowering tree. |
| <a id="taiga"></a>`taiga`<br>[02](REFERENCE_ATLAS.md#ref-02) · [14](REFERENCE_ATLAS.md#ref-14) · [15](REFERENCE_ATLAS.md#ref-15) | Evergreen silhouettes recede into low silver banks. | Wet needles give short glints. Ground litter stays darker and rougher. | Look through three stands in drizzle. |
| <a id="snowy_taiga"></a>`snowy_taiga`<br>[02](REFERENCE_ATLAS.md#ref-02) · [10](REFERENCE_ATLAS.md#ref-10) · [15](REFERENCE_ATLAS.md#ref-15) | Clouded blue snow lifts the dark gaps below conifers. | Dampen wind near snowy ground. Reserve silver highlights for frosted tips. | Check snow against trunk shadows in a squall. |
| <a id="old_growth_pine_taiga"></a>`old_growth_pine_taiga`<br>[02](REFERENCE_ATLAS.md#ref-02) · [14](REFERENCE_ATLAS.md#ref-14) · [16](REFERENCE_ATLAS.md#ref-16) | Low amber light cuts across open aisles of tall russet trunks. | Side light reveals bark grain. Sparse motes appear only inside shafts. | Place a player near a trunk for scale. |
| <a id="old_growth_spruce_taiga"></a>`old_growth_spruce_taiga`<br>[02](REFERENCE_ATLAS.md#ref-02) · [15](REFERENCE_ATLAS.md#ref-15) · [16](REFERENCE_ATLAS.md#ref-16) | Dense upper boughs shelter a cool green lower story. | Darken damp root zones while leaving thin seams of light on moss. | Walk from the forest into a gray clearing. |
| <a id="jungle"></a>`jungle`<br>[11](REFERENCE_ATLAS.md#ref-11) · [12](REFERENCE_ATLAS.md#ref-12) · [14](REFERENCE_ATLAS.md#ref-14) | A warm humid layer glows above a darker wall of foliage. | Wet leaf tips sparkle selectively. Broad leaves bend slowly behind fast edges. | Look through a moving canopy toward bright sky. |
| <a id="sparse_jungle"></a>`sparse_jungle`<br>[11](REFERENCE_ATLAS.md#ref-11) · [14](REFERENCE_ATLAS.md#ref-14) · [20](REFERENCE_ATLAS.md#ref-20) | Clear warm gaps alternate with pockets of soft green fill. | Increase grass response in openings. Keep shade under sparse crowns. | Cross the boundary into dense jungle. |
| <a id="bamboo_jungle"></a>`bamboo_jungle`<br>[13](REFERENCE_ATLAS.md#ref-13) · [14](REFERENCE_ATLAS.md#ref-14) · [16](REFERENCE_ATLAS.md#ref-16) | Thin vertical silhouettes break diagonal sun into narrow bars. | Anchor stalk bases. Filter narrow shadows into soft bands at distance. | Strafe sideways and check for strobing. |
| <a id="swamp"></a>`swamp`<br>[02](REFERENCE_ATLAS.md#ref-02) · [13](REFERENCE_ATLAS.md#ref-13) · [25](REFERENCE_ATLAS.md#ref-25) | A pale olive vapor layer rests just over still, tea-colored water. | Break long amber reflections with sparse ripples between pads. | Hold a lamp reflection beneath a low branch. |
| <a id="mangrove_swamp"></a>`mangrove_swamp`<br>[11](REFERENCE_ATLAS.md#ref-11) · [13](REFERENCE_ATLAS.md#ref-13) · [15](REFERENCE_ATLAS.md#ref-15) | Humid backlight separates arching root layers from dark sediment. | Limit foam to moving channels. Let root occlusion interrupt reflected sky. | Boat from a bright inlet beneath a root arch. |
| <a id="mushroom_fields"></a>`mushroom_fields`<br>[06](REFERENCE_ATLAS.md#ref-06) · [11](REFERENCE_ATLAS.md#ref-11) · [24](REFERENCE_ATLAS.md#ref-24) | Pearl sea light and cool lilac shade isolate the colored caps. | Give caps soft grazing light and muted undersides. Keep spores sparse and unlit. | Read red and brown caps against a white horizon. |

<a id="group-3"></a>

## Overworld · Grassland and dry country

| Biome and sources | Light and atmosphere | Surface and motion | Review shot |
| --- | --- | --- | --- |
| <a id="plains"></a>`plains`<br>[14](REFERENCE_ATLAS.md#ref-14) · [20](REFERENCE_ATLAS.md#ref-20) · [23](REFERENCE_ATLAS.md#ref-23) · [24](REFERENCE_ATLAS.md#ref-24) | Long, legible shadows travel across a field of warm and cool greens. | Move grass in coherent patches separated by pauses. | Watch a sunset shadow slide past a post. |
| <a id="sunflower_plains"></a>`sunflower_plains`<br>[14](REFERENCE_ATLAS.md#ref-14) · [20](REFERENCE_ATLAS.md#ref-20) · [24](REFERENCE_ATLAS.md#ref-24) | Low gold light outlines flower heads against a cooler field. | Preserve petal highlights and dark centers under backlight. | Walk down a row with the sun in view. |
| <a id="meadow"></a>`meadow`<br>[03](REFERENCE_ATLAS.md#ref-03) · [12](REFERENCE_ATLAS.md#ref-12) · [24](REFERENCE_ATLAS.md#ref-24) | Clear air opens a flower carpet onto blue, snow-cut peaks. | Retain colored clumps and green breaks as individual stems disappear. | Pull back until flowers read as patches. |
| <a id="savanna"></a>`savanna`<br>[14](REFERENCE_ATLAS.md#ref-14) · [19](REFERENCE_ATLAS.md#ref-19) · [20](REFERENCE_ATLAS.md#ref-20) | Dry gold grass and narrow tree shadows sit below a pale horizon. | Raise fine dust in exposed gusts. Keep shaded soil red-brown. | Check a long acacia shadow at low sun. |
| <a id="savanna_plateau"></a>`savanna_plateau`<br>[12](REFERENCE_ATLAS.md#ref-12) · [17](REFERENCE_ATLAS.md#ref-17) · [20](REFERENCE_ATLAS.md#ref-20) | Clear air on the tableland overlooks a lower ochre haze. | Rim the lip of the plateau. Leave the shaded wall cooler. | Look down into haze then turn inland. |
| <a id="windswept_savanna"></a>`windswept_savanna`<br>[03](REFERENCE_ATLAS.md#ref-03) · [19](REFERENCE_ATLAS.md#ref-19) · [20](REFERENCE_ATLAS.md#ref-20) | Alternating light and fast shade cross dramatic bare slopes. | Strong wind bends crowns and grass in bursts. Bare rock stays fixed. | Track a gust from crest to lee. |
| <a id="desert"></a>`desert`<br>[17](REFERENCE_ATLAS.md#ref-17) · [19](REFERENCE_ATLAS.md#ref-19) · [37](REFERENCE_ATLAS.md#ref-37) | A shallow honey-colored dust bank swallows successive horizons. | Fine sand relief follows the wind on exposed tops. Sandstone holds ridges. | Keep two arch openings distinct in dust. |
| <a id="badlands"></a>`badlands`<br>[17](REFERENCE_ATLAS.md#ref-17) · [18](REFERENCE_ATLAS.md#ref-18) · [19](REFERENCE_ATLAS.md#ref-19) | Peach dusk picks out red terraces against mauve distance. | Keep natural clay layers visible in warm light and shaded cuts. | Hold the low moon between two mesas. |
| <a id="eroded_badlands"></a>`eroded_badlands`<br>[17](REFERENCE_ATLAS.md#ref-17) · [18](REFERENCE_ATLAS.md#ref-18) · [37](REFERENCE_ATLAS.md#ref-37) | A thin copper rim separates spires from cool dusty ravines. | Give recesses quiet red bounce and keep sunlit pillars textured. | Orbit a pillar with a second behind it. |
| <a id="wooded_badlands"></a>`wooded_badlands`<br>[14](REFERENCE_ATLAS.md#ref-14) · [17](REFERENCE_ATLAS.md#ref-17) · [18](REFERENCE_ATLAS.md#ref-18) | Dark crowns cast green-edged shadows over terracotta in warm air. | Limit leaf transmission to the tree line. Keep distant layers legible. | Compare a shaded ledge with a bare ledge. |

<a id="group-4"></a>

## Overworld · Coasts and water

| Biome and sources | Light and atmosphere | Surface and motion | Review shot |
| --- | --- | --- | --- |
| <a id="river"></a>`river`<br>[12](REFERENCE_ATLAS.md#ref-12) · [13](REFERENCE_ATLAS.md#ref-13) · [14](REFERENCE_ATLAS.md#ref-14) | Foliage and bridges interrupt gold light over green-brown shallows. | Carry reflected streaks downstream. Split wakes at posts and reconnect them beyond. | Remove a post and watch the old wake clear. |
| <a id="frozen_river"></a>`frozen_river`<br>[09](REFERENCE_ATLAS.md#ref-09) · [10](REFERENCE_ATLAS.md#ref-10) · [13](REFERENCE_ATLAS.md#ref-13) | Pale blue light leaks through ice above a dark channel. | Stop exposed ripples at the ice edge. Preserve flow in open leads. | Pass under a frozen span and resurface. |
| <a id="beach"></a>`beach`<br>[11](REFERENCE_ATLAS.md#ref-11) · [20](REFERENCE_ATLAS.md#ref-20) · [25](REFERENCE_ATLAS.md#ref-25) | Low peach sun warms the dry beach above a cooler wet strip. | Let the wash leave a short-lived sheen. Optional night glints follow breakers. | Follow one advancing and receding line of foam. |
| <a id="snowy_beach"></a>`snowy_beach`<br>[09](REFERENCE_ATLAS.md#ref-09) · [10](REFERENCE_ATLAS.md#ref-10) · [15](REFERENCE_ATLAS.md#ref-15) | White snow grades into gray slush beside a steel-blue sea. | Keep wet grit, snow and surf distinct in shade. | Turn until a breaker overlaps the snow. |
| <a id="stony_shore"></a>`stony_shore`<br>[07](REFERENCE_ATLAS.md#ref-07) · [15](REFERENCE_ATLAS.md#ref-15) · [22](REFERENCE_ATLAS.md#ref-22) | Rain haze softens distant headlands behind a black, wet bank. | Break a narrow foam front at individual rocks. Cast spray only on the wet side. | Watch one wave recede in a storm. |
| <a id="warm_ocean"></a>`warm_ocean`<br>[11](REFERENCE_ATLAS.md#ref-11) · [20](REFERENCE_ATLAS.md#ref-20) · [25](REFERENCE_ATLAS.md#ref-25) | Clear turquoise over reefs turns blue beyond the drop. Peach sky reflects at grazing angles. | Let bright sand lift shallow water. Restrict optional glow to disturbed patches after dark. | Dive over a reef then revisit at midnight. |
| <a id="lukewarm_ocean"></a>`lukewarm_ocean`<br>[11](REFERENCE_ATLAS.md#ref-11) · [13](REFERENCE_ATLAS.md#ref-13) · [25](REFERENCE_ATLAS.md#ref-25) | Sea green softens distant seabed detail under mild haze. | Shift from short ripples in coves to scattered caps offshore. | Boat out past the last visible sand patch. |
| <a id="deep_lukewarm_ocean"></a>`deep_lukewarm_ocean`<br>[11](REFERENCE_ATLAS.md#ref-11) · [25](REFERENCE_ATLAS.md#ref-25) · [29](REFERENCE_ATLAS.md#ref-29) | Cobalt troughs hold narrow green crests under warm cloud breaks. | Reduce bed contribution with depth. Group caps into long crossing swells. | Turn across a moving line of sun glints. |
| <a id="ocean"></a>`ocean`<br>[11](REFERENCE_ATLAS.md#ref-11) · [15](REFERENCE_ATLAS.md#ref-15) · [22](REFERENCE_ATLAS.md#ref-22) · [23](REFERENCE_ATLAS.md#ref-23) | Open sky moves from silver to dark blue with the cloud deck. | Let sheltered sounds go quiet beside irregular, wind-driven offshore peaks. | Compare low and high views of one headland. |
| <a id="deep_ocean"></a>`deep_ocean`<br>[15](REFERENCE_ATLAS.md#ref-15) · [22](REFERENCE_ATLAS.md#ref-22) · [26](REFERENCE_ATLAS.md#ref-26) | Dark, blue-green water carries broken sky reflections and deep absorption. | Separate long swells from short wind ripples. Keep calm troughs nearly black at night. | Watch a crest occult the horizon and dive. |
| <a id="cold_ocean"></a>`cold_ocean`<br>[10](REFERENCE_ATLAS.md#ref-10) · [15](REFERENCE_ATLAS.md#ref-15) · [22](REFERENCE_ATLAS.md#ref-22) | A slate surface picks up a cold, low cloud ceiling. | Keep rain flecks small against longer chop. Whitecaps have gray undersides. | Turn into the rain at water level. |
| <a id="deep_cold_ocean"></a>`deep_cold_ocean`<br>[09](REFERENCE_ATLAS.md#ref-09) · [15](REFERENCE_ATLAS.md#ref-15) · [29](REFERENCE_ATLAS.md#ref-29) | Blue-black depths frame pale shafts under a fissure in the clouds. | Limit visible spray to compressing crests. Absorb warm bed color quickly. | Submerge under a passing storm front. |
| <a id="frozen_ocean"></a>`frozen_ocean`<br>[09](REFERENCE_ATLAS.md#ref-09) · [10](REFERENCE_ATLAS.md#ref-10) · [15](REFERENCE_ATLAS.md#ref-15) | White caps and luminous cyan ice interrupt a calm, dark mirror. | Damp swell near ice and break the reflection at the foot of each floe. | Pass through a narrow lead beside an iceberg. |
| <a id="deep_frozen_ocean"></a>`deep_frozen_ocean`<br>[09](REFERENCE_ATLAS.md#ref-09) · [10](REFERENCE_ATLAS.md#ref-10) · [26](REFERENCE_ATLAS.md#ref-26) | A dark navy drop makes the underside of thick ice visible. | Mute the sky below continuous ice. Keep open leads as the brightest source. | Look toward an opening from below the shelf. |

<a id="group-5"></a>

## Overworld · Caves and fallback

| Biome and sources | Light and atmosphere | Surface and motion | Review shot |
| --- | --- | --- | --- |
| <a id="lush_caves"></a>`lush_caves`<br>[06](REFERENCE_ATLAS.md#ref-06) · [09](REFERENCE_ATLAS.md#ref-09) · [12](REFERENCE_ATLAS.md#ref-12) · [13](REFERENCE_ATLAS.md#ref-13) | Amber berries illuminate hanging leaves against a deep green chamber. | Let a waterfall scatter light near impact. Keep dark pools reflective under cover. | Block the skylight and isolate one berry vine. |
| <a id="dripstone_caves"></a>`dripstone_caves`<br>[03](REFERENCE_ATLAS.md#ref-03) · [07](REFERENCE_ATLAS.md#ref-07) · [09](REFERENCE_ATLAS.md#ref-09) | Sparse warm pools separate dark mineral teeth at several depths. | Give damp points tiny glints and matte bases. Keep reflected lava confined. | Turn a lamp behind a column and inspect the far side. |
| <a id="deep_dark"></a>`deep_dark`<br>[06](REFERENCE_ATLAS.md#ref-06) · [26](REFERENCE_ATLAS.md#ref-26) · [28](REFERENCE_ATLAS.md#ref-28) | Very low blue-gray fill preserves the edge of a step near sparse cold accents. | Confine cyan response to valid sources. Respect darkness and occlusion. | Walk away from a source without brightening the whole room. |
| <a id="the_void"></a>`the_void`<br>[26](REFERENCE_ATLAS.md#ref-26) · [31](REFERENCE_ATLAS.md#ref-31) | Use the active dimension’s neutral air, with clear negative space. | Keep player builds responsive to real sources. Skip inferred soil and biome particles. | Traverse an empty platform and reload. |

<a id="group-6"></a>

## Nether · Heat and ash

| Biome and sources | Light and atmosphere | Surface and motion | Review shot |
| --- | --- | --- | --- |
| <a id="nether_wastes"></a>`nether_wastes`<br>[05](REFERENCE_ATLAS.md#ref-05) · [07](REFERENCE_ATLAS.md#ref-07) · [08](REFERENCE_ATLAS.md#ref-08) | Amber light radiates from exposed lava under cooler soot haze. | Cooling islands fracture over hot channels. Dark netherrack holds red detail. | Look from a lava coast into a roofed passage. |
| <a id="basalt_deltas"></a>`basalt_deltas`<br>[03](REFERENCE_ATLAS.md#ref-03) · [05](REFERENCE_ATLAS.md#ref-05) · [07](REFERENCE_ATLAS.md#ref-07) · [08](REFERENCE_ATLAS.md#ref-08) | Charcoal pillars interrupt glowing, source-lit plumes. | Ribbons accelerate down falls. Ash fades into shadow and hot flecks cool in flight. | Hide a lava fall behind a basalt fin. |
| <a id="crimson_forest"></a>`crimson_forest`<br>[05](REFERENCE_ATLAS.md#ref-05) · [06](REFERENCE_ATLAS.md#ref-06) · [16](REFERENCE_ATLAS.md#ref-16) | Garnet shade surrounds small honey pools under deep red crowns. | Shroomlights illuminate adjacent stems. Keep dark grain between bright patches. | Occlude a shroomlight with a stem. |
| <a id="warped_forest"></a>`warped_forest`<br>[06](REFERENCE_ATLAS.md#ref-06) · [09](REFERENCE_ATLAS.md#ref-09) · [13](REFERENCE_ATLAS.md#ref-13) · [28](REFERENCE_ATLAS.md#ref-28) | Petrol-blue haze separates turquoise crowns from warmer lamps. | Let warped foliage scatter cool fill. Keep orange sources locally distinct. | Turn between a warm light and soul fire. |
| <a id="soul_sand_valley"></a>`soul_sand_valley`<br>[06](REFERENCE_ATLAS.md#ref-06) · [18](REFERENCE_ATLAS.md#ref-18) · [19](REFERENCE_ATLAS.md#ref-19) · [31](REFERENCE_ATLAS.md#ref-31) | Thin cyan strata hang beyond ochre grit and dark skeletal silhouettes. | Lift sparse cool ash along the valley. Give soul lights tight pale centers. | Move from a blue flame to an amber lava bank. |

<a id="group-7"></a>

## End · Islands and orbit

| Biome and sources | Light and atmosphere | Surface and motion | Review shot |
| --- | --- | --- | --- |
| <a id="the_end"></a>`the_end`<br>[27](REFERENCE_ATLAS.md#ref-27) · [30](REFERENCE_ATLAS.md#ref-30) · [32](REFERENCE_ATLAS.md#ref-32) · [35](REFERENCE_ATLAS.md#ref-35) · [36](REFERENCE_ATLAS.md#ref-36) | A cream and rust giant rises above black towers, lit from one direction. | Ring gaps hold against the towers. End stone catches a faint warm edge. | Orbit a pillar and inspect the moving planet boundary. |
| <a id="end_highlands"></a>`end_highlands`<br>[29](REFERENCE_ATLAS.md#ref-29) · [30](REFERENCE_ATLAS.md#ref-30) · [34](REFERENCE_ATLAS.md#ref-34) · [35](REFERENCE_ATLAS.md#ref-35) | High island tops receive pearl fill beneath soft blue limbs and ivory storm decks. | Give exposed stone a restrained sheen and preserve dark tower bases. | Fly above the highest spire toward a bright limb. |
| <a id="end_midlands"></a>`end_midlands`<br>[27](REFERENCE_ATLAS.md#ref-27) · [31](REFERENCE_ATLAS.md#ref-31) · [33](REFERENCE_ATLAS.md#ref-33) · [34](REFERENCE_ATLAS.md#ref-34) | A thin lilac layer separates shelves under an oblique icy ring. | Use soft lower-sky reflection on polished facets. Keep stairs clear against the haze. | Cross a bridge toward a bright ring. |
| <a id="end_barrens"></a>`end_barrens`<br>[28](REFERENCE_ATLAS.md#ref-28) · [31](REFERENCE_ATLAS.md#ref-31) · [33](REFERENCE_ATLAS.md#ref-33) · [37](REFERENCE_ATLAS.md#ref-37) | A cold, narrow grazing light reveals rough margins against a quiet sky. | Limit dust to the rim of actual terrain and fade it before open void. | Look down over an island edge into darkness. |
| <a id="small_end_islands"></a>`small_end_islands`<br>[26](REFERENCE_ATLAS.md#ref-26) · [27](REFERENCE_ATLAS.md#ref-27) · [28](REFERENCE_ATLAS.md#ref-28) · [32](REFERENCE_ATLAS.md#ref-32) · [36](REFERENCE_ATLAS.md#ref-36) | Dark gaps between islands expose sparse filaments and one distant satellite. | Filter small highlights in flight. Preserve the silhouettes of tiny landing sites. | Glide past a satellite aligned with a near island. |
