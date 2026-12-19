# Halcyon Shaders

**A Minecraft Java shader for Iris, built around moving water, block-shaped skies and in-game photography.**

![Foam drifts past a wooden dock above a turquoise reef](gallery/harbor.jpg)

**Halcyon** *(HAL-see-uhn)* describes a peaceful, happy time remembered fondly. Think of the first house you built beside a lake, and the view from its door when the sun came up.

> **Development preview.** This repository contains the project guide and in-game screenshots. Shader source and installable builds are not distributed here. GitHub’s “Download ZIP” contains only the showcase.

Halcyon is an unofficial modification of [Complementary Reimagined r5.10](https://www.complementary.dev/reimagined/) by **EminGT and Complementary Development**. Visit the [official Complementary website](https://www.complementary.dev/) for the original shader. Halcyon is independently maintained by [SteakTheStake](https://github.com/SteakTheStake).

## From the shore to the End

- **Oceans and rivers** — Biome tint, visible shallows, wind-driven waves, breaking foam, waterfall spray and blue-green bioluminescence at night.
- **Weather and light** — Layered clouds, distant curtains of rain, wet stone, shifting reflections and light patterns on the seabed.
- **Ice and lava** — Light filters through fractured blue ice. In the Nether, dark crust separates currents of glowing lava.
- **The End** — A gas giant with moving cloud layers, a distant Overworld and moon, comets and a black hole that bends the star field. Choose spheres or rounded cubes with matching rings.
- **Photography** — Daylight, Tungsten and Monochrome film stocks, aperture controls, grain, halation and long exposure.
- **Pixelated effects** — Match splashes, foam, ice and lighting to your textures. Choose 8×8 through 256×256, use the default 16×16 grid or switch it off.

![A cube gas giant with square rings above the purple haze of the End](gallery/end.jpg)

## Three places to start

| Where to go | What to try |
| --- | --- |
| A shallow reef at noon | Look straight down to see the light move across the seabed. Return at night and turn up **Oceans and Rivers → Bioluminescent Oceans**. |
| A waterfall at dusk | Stand still, open **Photography → Long Exposure** and try one second. Wait for the moving water to soften before taking the shot. |
| The End | Look west for the gas giant and east for the black hole. Under **The End**, adjust **Cube Bevel** and **Gas Giant Atmosphere** separately. |

## Gallery

| A river meets the cliff | Daylight through glacial ice |
| --- | --- |
| ![A cliffside waterfall breaks into spray above a clear pool](gallery/falls.jpg) | ![Blue daylight catches fine cracks in the walls of an ice cave](gallery/ice.jpg) |
| **Lava below a Nether overhang** | **First light on the coast** |
| ![Glowing currents and dark crust on a Nether lava lake](gallery/nether.jpg) | ![Low sunlight over a grassy shoreline at dawn](gallery/sunrise.jpg) |

These are Minecraft screenshots from development builds. Settings, resource packs and the appearance of the planets can vary between captures.

## Quality presets

**Ultra → High → Medium → Low → Potato** changes the cost of shadows, clouds, lighting, reflections and texture sampling. Your film stock, palette, effect grid and planet shapes stay put.

| Preset | Shadow distance in blocks | Light volume width | Reflection scale | Anisotropic filtering |
| --- | ---: | ---: | ---: | ---: |
| Ultra | 224 | 256 | 100% | 8× |
| High | 192 | 192 | 50% | 8× |
| Medium | 160 | 192 | 50% | 4× |
| Low | 112 | 128 | 50% | 4× |
| Potato | 64 | 128 | 50% | Off |

For a sharp gameplay view, choose **Photography → Camera Lens → Lens Mode → Sharp** and turn off **Camera Motion Blur**. For the film look, start with Tungsten at dusk. **Halcyon Essentials** holds the pixel grid and material source.

**Flashing lights** — Gas Giant Lightning and storm lightning are enabled by default. If you are sensitive to flashes, disable **The End → Gas Giant Lightning** and **Sky and Clouds → Lightning** before entering a world. Minecraft's own lightning can still flash.

## Development setup

Minecraft Java Edition 1.21.11 with Fabric and Iris. Other configurations have not been verified. If you report a visual issue, include your GPU, Minecraft and Iris versions, preset, resource packs, dimension and a screenshot.

## Credits and licensing

AI tools assisted with shader programming and project writing. The pack includes AI-generated textures for water, ice and celestial bodies. The gallery shows gameplay captured with the shader.

The underlying shader is covered by the **Complementary License Agreement 1.8** included in the [original r5.10 download](https://modrinth.com/shader/complementary-reimagined/version/RKfUB9VC). This page does not grant permission to redistribute shader files. Halcyon is independent of Complementary Development, Mojang and Microsoft.
