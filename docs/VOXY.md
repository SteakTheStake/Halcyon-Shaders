# Overworld Voxy experiment

## Target and evidence

This callback targets the local Fabric set for Minecraft 26.3, with Voxy 0.2.20-beta at commit `5bf33350a1cc7bb7e2b5d947b236c56d878b8a7d`, Iris 1.11.7 and Sodium 0.9.2. The files identify the target. A matching game session is still pending. There is no Voxy dependency for vanilla Iris.

The mod reads a version 1 manifest and the two external callbacks from the Overworld program directory. The separate `VOXY` rendering macro has value 3 in this build. The mod provides the fragment inputs, uniforms and depth transformation. See Cortex's [patch API](https://github.com/MCRcortex/voxy/blob/5bf33350a1cc7bb7e2b5d947b236c56d878b8a7d/src/main/java/me/cortex/voxy/client/iris/IrisShaderPatch.java), [uniform integration](https://github.com/MCRcortex/voxy/blob/5bf33350a1cc7bb7e2b5d947b236c56d878b8a7d/src/main/java/me/cortex/voxy/client/iris/IrisVoxyRenderPipelineData.java) and [rendering macro](https://github.com/MCRcortex/voxy/blob/5bf33350a1cc7bb7e2b5d947b236c56d878b8a7d/src/main/java/me/cortex/voxy/client/mixin/iris/MixinStandardMacros.java). This AI-assisted implementation uses those public interfaces. The pack contains no mod files or third-party shader assets.

## Render path

- Both callbacks write scene-linear color into target 0. Far water uses an integrated sky reflection with tinted transmission. The translucent callback enables source-alpha blending on color alone.
- Target 5 receives the classification `(0, 0, 0, 0.065)`. Its nearest 8-bit alpha value is 17/255. The resolve reads the exact texel and accepts the tag only at vanilla sky depth. Untagged sky still runs through the sky program. The value stays below the threshold for ordinary near-field diffuse receivers and above the value for lamp donors.
- Voxy owns distant depth. The far material computes haze from its inverse projection and shares the native key, diffuse sky and lamp functions. Distance haze, water reflectance and far emission are approximations. The patch omits nearby contact shadows, screen-space transport, texture relief and individual wave displacements on far geometry.
- The Overworld alone has a callback. Test this path with Distant Horizons absent. The pack makes no combined-renderer claim.

## Checks

Run the synthetic GL probes with `python -B tools/voxy_checks.py`. To check the pinned mod as well, set `VOXY_JAR` to the installed Voxy jar path before running the probes. The optional test reads version, public property names, resource entry names and the callback signature. The GL tests use invented tile samples. They check light direction, tint, haze, translucent water and preservation of tagged distant color at sky depth through the actual deferred resolve.

These checks do not execute the mod, its shader transformer, or the game. Confirm the host's face ordering, lightmap normalization, tint semantics, matrix convention and reverse depth on the target client. Before enabling a compatibility claim, inspect a shoreline crossing the near terrain boundary, a slow horizon pan, a rapid turn, altered render distance and a resource reload. Record seams, sky holes, glass ordering, stale tags, costs and any compiler log. Repeat the route without Voxy on the same Iris build.
