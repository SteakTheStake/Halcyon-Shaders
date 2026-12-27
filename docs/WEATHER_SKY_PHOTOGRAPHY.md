# Weather, sky and photography

Start on an exposed headland in late afternoon. A shower crosses the sun. Turn around and the last lit streaks of rain carry pieces of a rainbow. Wait for night and a pale, torn band emerges between the clouds. The sea goes almost black. A wave folds over and blue points bloom along the foam. Set a one-second shutter and photograph the path the water took.

This is the first sequence to build around. The player should be able to find it by watching the light. Every effect needs a reason to appear and a reason to disappear. Numbers below refer to the [reference atlas](REFERENCE_ATLAS.md). The pictures supply cues for light, movement and scale. The renderer generates the effects in GLSL.

## Try these in Preview 21

| Picture to hunt | What to do | What makes the shot work | References |
| --- | --- | --- | --- |
| A broken rainbow | Stand high over open water, with a low afternoon sun behind you. Keep **Rain Curtains** on as a shower clears. | Lit portions of the rain column color the arc. Look closely for a dimmer reversed arc and a darker gap. In heavy overcast the light source disappears. | 03, 15, 20, 22 |
| Silver rain | Turn into the light during the same clearing. Look along the horizon beyond the headland. | The thin shoulders of the slanted curtains catch forward light. Their illumination uses the cloud shadow field that crosses the land. | 04, 13, 14, 15 |
| A cloud lit from within | Put a late sun just behind a bank, with High or Ultra clouds. | The sunward probe distinguishes lit folds from dense interiors. Fine wisps break up the rim. Hold a dark trunk or tower against the light to judge the result. | 03, 04, 16, 20, 35 |
| A river of stars | Find a clear, moonless night. Look up, then lower the view to include the horizon. Repeat at full moon. | Star clusters, warm dust and dark rifts turn with celestial time. Cloud and moonlight control contrast. The sea takes the broad glow and leaves out the individual points that would sparkle excessively. | 17, 25, 26, 28 |
| A wave full of light | Enable **Bioluminescence**, choose **Surface Pixel Grid → Smooth** and stand a few blocks above exposed night water. | Breaking fronts carry cyan points over a deeper blue wash. Dark spaces survive between the crests. The fine points fade with distance. The effect starts off. | 11, 15, 25 and the close ocean photographs |
| A warm print | Put a lantern on dark timber against a blue sky. Use **Daylight** or **Tungsten**. Compare **Film Camera** off, then **Highlight Glow** at zero. | A narrow warm halo spills onto the dark side of the edge. The wider haze stays neutral. The two controls separate the whole film treatment from optical spill. | 06, 13, 16, 20, 31 |
| A one-second sea | Set **Film Camera** on, **Exposure Metering → Manual**, **Long Exposure → 1 second**. Hold still, then try **Light Trails**. Move to start again. | The normal shutter averages linear light. Light Trails gives brief glints extra weight without lifting a steady gray patch. The shutter holds its result. Turn Long Exposure off to resume normal play. | 13, 22, 25, 26 and the flow-line study |

The [weather comparison](../out/Weather.html), [film comparison](../out/Camera.html) and [shutter comparison](../out/Trails.html) open locally after [running the route](PLAYTEST.md#weather-and-camera-comparison). The primary bow is the reliable target in the clearing capture. The secondary is subtle and easier to check in the angular test.

## Next three experiments, in order

### 1. A shadow on the clouds

**Shot.** Climb above the fog before sunset. Face away from the sun. Your shadow stretches over the cloud below, with a small colored glory around its head. Step behind a rock and lose the light. As the mist breaks up, fragments of the ring hang on the last lit wisps. Inspired by the summit, pines and glacier in 01, 02 and 04.

**Prototype.** Accumulate lit mist and its distance during the existing air integration. Evaluate a narrow angular scattering profile once per ray around the direction opposite the sun. Use the same light-space visibility as the fog for the projected shadow. First confirm that the local player reaches that shadow map. Where the caster is unavailable, render only the scattering the real geometry supports. Never draw a fixed human outline.

**Test.** Walk from a ridge into cover, turn 180 degrees, change field of view and descend through the cloud. Keep the ring angularly stable and invisible in dry air or behind opaque ground. Target one extra scalar accumulator and no additional shadow fetch per march sample. Measure cost in the summit flight before enabling it.

### 2. The wind gets there first

**Shot.** A strip of the fjord loses its mirror reflection. Grass bends at the water's edge. Seconds later, the rain reaches the headland. Farther away a second curtain evaporates into ragged tails above the sea, leaving that water smooth. Inspired by 12, 13, 15, 22 and 29.

**Prototype.** Sample a low-frequency world-space rain field slightly ahead along the current wind. Use the leading gradient to widen the water highlight and bend exposed vegetation. Shift the visible rain by height through that field. Fade the base with a dry-air mask. Keep actual rain impacts tied to the game weather, local exposure and the wet part of the column.

**Test.** Lock the camera above one sheltered inlet and one open channel. Track the order of roughening, impact rings and clearing. A stationary boat must see the band approach. Walking across a biome boundary must not drag it along. Budget one coarse sample per exposed water fragment and reuse it across the roughness terms.

### 3. A photograph with two shutter speeds

**Shot.** Photograph a bright waterfall under the stars. The water becomes a white ribbon. Grass bends sharply in the same frame and the sky retains pinprick stars. Reverse the selection to draw the path of the stars over sharp waves. Inspired by 12, 15, 25 and 26.

**Prototype.** Add a **Moving water / Sky** selection to the existing tripod shutter. Choose surfaces from the current material and depth classification. Show current light outside the selected layer and retain history only within it. Test an occupancy bit alongside the shutter clock before considering another buffer. Sky motion must follow elapsed celestial time. A frozen clock yields points.

**Test.** Swing a foreground reed through the waterfall and hold the scene for four seconds. Reject streaks across the reed and any history after leaving the tripod. Use the linear shutter as the control. This effect belongs in photography mode only.

## Further shots worth building

| Shot | Visual hook | Cheapest first experiment and rejection test | References |
| --- | --- | --- | --- |
| The mountain's second sunset | The valley goes dark while a triangular mountain shadow climbs the pink air above it. | Reuse sun visibility along the existing fog ray. Compare the lit ridge and shadow direction through sunset. Reject a wedge that follows the camera. | 01, 04, 17, 18 |
| White bow at the tree line | A nearly white arc in fine mist gives way to separated colors in coarser rain below. | Blend angular widths using the relative contributions of mist and rain. Keep one source of energy across the blend. Reject doubled bows at the transition. | 02, 14, 15 |
| The storm inside the wave | A distant strike lights one cloud tower. A broken reflection reaches the cove, briefly revealing green water inside each crest. | Drive cloud light and transmission from a shared, bounded event envelope with a reduced-flash option. Check that the far bank blocks reflections. Avoid repeated full-screen flashes. | 22, 23 and the backlit breaker |
| The last light under the ice | A passing opening in the sky sweeps a turquoise patch across the inside of a blue arch. | Couple transmitted skylight to the same projected cloud field. Use the ice thickness estimate and the existing sun direction. A sealed tunnel stays dark. | 09, 10 |
| The shore after the wave | A receding crest leaves short, dying blue threads across wet rock. | Prototype a world-space approximation from a second, slightly older shore phase on wet rock near water. Test at two sea levels. Discard it if dry cliffs light up. | 07, 11, 25 |
| A window with two skies | A half-submerged view holds the stars over water and their compressed image within Snell's window below the same moving lip. | Test a narrow transition using the local wave height and the refracted direction on either side of the eye. Reject duplicate fog and a seam through foreground glass. | 09, 11, 25, 26 |
| Sunset through a ring gap | In the End, a stripe of cold light sweeps a floating island as a gap in the giant's rings passes the light source. | Intersect a ray toward the key light with the actual ring plane. Filter the ring opacity analytically. Reject any shadow without a matching transit in the sky. | 30, 32, 33, 34, 36 |
| A portrait of the night side | The crescent of a distant world lights the highest part of a cloud deck. The planet's scattered copper lights vanish in daylight. | Use the existing planetary terminator and low-frequency land mask. Fade points below pixel size. Test both sky shapes through a full orbit. | 27, 31, 35, 36 |

## Admission to a preset

1. Capture the intended moment and its absence from the same spot with fixed exposure. Compare the feature alone before tuning film.
2. Check its direction in reflections, behind a foreground silhouette and during a slow pan. Also check a roof, a cave and a dimension change.
3. Record matched median and tail GPU times. Start with a **0.25 ms incremental target** for each gameplay experiment at 1440p on the reference GPU. This is a design target. Keep costly choices optional and review the combined frame against the [full budget](DESIGN.md#4-a-frame-budget-with-a-way-to-test-it).
4. Keep the ordinary view usable. A rare effect should reward finding the right weather or viewpoint. A player should never need to chase a slider to make it stop.
