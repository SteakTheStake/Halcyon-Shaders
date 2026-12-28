# Planet texture sources

I used the built-in OpenAI ImageGen tool to generate six original, separate maps for Halcyon Native Preview 31. The shader uses the PNG output directly. No stock images, pre-existing game assets or downloaded textures were used. The supplied space references informed the descriptions. The project should retain its AI-assisted attribution. Check current rights before any public release.

## Prompts

Each prompt starts with the following text, then the individual description below.

Create one production texture asset, a full bleed 2:1 landscape equirectangular planetary surface UV map, suitable for wrapping onto a 3D sphere. Flat rectangular unwrapped projection from pole at top to opposite pole at bottom with low detail at polar edges. Seamless left and right edges, evenly exposed diffuse data. Fill every edge, no globe, no limb, no starfield, no visible borders, no shading gradient, no baked sun, no text or marks or grid.

- [jet.png](../shaders/textures/orbit/jet.png) uses `hnJet`. Deep weather deck color of a gigantic gas planet. Photographic planetary science mosaic, complex horizontal jets of cinnamon, ochre, biscuit, cream and russet, petrol blue breaks into deeper atmosphere, huge salmon cyclone around 44% across and 42% down, satellite vortices visibly interacting. Exquisitely detailed marble eddies and very fine wisps.

- [cirrus.png](../shaders/textures/orbit/cirrus.png) uses `hnCirrus`. Pure black and white upper atmospheric density mask of a gas giant. High altitude wispy veil clouds in large ragged flowing east-west belts. Ultra detailed thin curled parallel turbulent filaments, pale gray ropy strands, small white rotating eddies on a mostly pure black clear background with sparse coverage, vertically alternating.

- [sea.png](../shaders/textures/orbit/sea.png) uses `hnOceanWorld`. Dry-clear surface color satellite map of a cloudless ocean exoplanet with huge deep Prussian blue oceans covering 70%, thin teal continental shelves, original scattered fractured continents cut by many inlets, muted petrified moss tones, pale arid mountain ranges, a little ice at poles. No recognizable Earth geography and zero clouds.

- [weather.png](../shaders/textures/orbit/weather.png) uses `hnWeatherDeck`. Pure monochrome cloud opacity map for the high altitude weather of an ocean world. Satellite view of isolated curling white weather systems including a giant swirling cyclone and several delicate long feathery lines of cumulus, scattered tiny gaps and wispy cirrus across a mostly pitch black ground. Thin clouds gray, densest white, cloud coverage 40%, fine atmospheric detail. No land or sea.

- [regolith.png](../shaders/textures/orbit/regolith.png) uses `hnRegolith`. Airless moon albedo of weathered fine dark mineral regolith. Dusty neutral stone gray with rusty ocher uplands, light ejecta rays crossing deep slate gray basalt maria, varied crater sizes from minute marks to several widely separated medium rayed impact basins. Sharp realistic lunar orbiter detail, gentle variation. No atmosphere.

- [relief.png](../shaders/textures/orbit/relief.png) uses `hnCrater`. Single-channel grayscale elevation texture for an airless moon, orthographic lunar DEM height map. Medium neutral gray ground, white narrow ridges around craters, muted dark gray bowl floors, scattered central peaks. Several medium craters, mostly smaller craters, tiny impacts and undulating fine detail, a couple smooth patches of flat plains. Height only. No baked lighting or visible cast shadows.

## Use in the End

Base color is decoded to linear light. The gas giant and ocean planet each sample a separate wind-driven cloud map at the eye and sun intersections. The airless moon uses the relief map to perturb the surface normal under grazing light. The grayscale maps are density or elevation data, with no transfer curve applied. The moon's two maps were generated independently. The shader uses the larger mineral markings for color and derives local crater lighting from the elevation map.
