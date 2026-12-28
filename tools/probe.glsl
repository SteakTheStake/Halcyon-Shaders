#version 330 core
#define HN_OVERWORLD 1
#define HN_TERRAIN 1
#include "/lib/settings.glsl"
// The test supplies one receiver and an opaque bed. There is no shadow
// voxelization in this draw to populate local light or reflection volumes.
#undef HN_LOCAL_REFLECTIONS
#define HN_LOCAL_REFLECTIONS 0
#undef HN_LAMPLIGHT
#define HN_LAMPLIGHT 0
#undef HN_FLOOD_GI
#define HN_FLOOD_GI 0
#include "/lib/environment.glsl"
#include "/lib/light.glsl"
uniform sampler2D colortex4;
uniform sampler2D depthtex1;
#include "/lib/reflection.glsl"
#include "/lib/water.glsl"

in vec2 texcoord;
uniform vec2 light;
uniform float visibility;
uniform float distanceToFace;
uniform bool water;
layout(location=0) out vec4 surface;
layout(location=1) out vec4 fogged;

void main() {
    // A plane parallel to the camera, facing the eye. Keep positions continuous
    // across the patch so water derivatives see the true pixel footprint.
    vec3 viewRay = (gbufferProjectionInverse * vec4(texcoord*2.0-1.0, 1, 1)).xyz;
    vec3 p = mat3(gbufferModelViewInverse) * (viewRay * distanceToFace);
    vec3 n = gbufferModelViewInverse[2].xyz;
    vec3 sun = hnSunWorld();
    vec3 rgb;
    if (water) {
        rgb = hnWater(p, n, vec3(0.21, 0.58, 0.76), light, sun, visibility,
                      texcoord, frameTimeCounter, rainStrength, isEyeInWater == 1, true, vec2(0.0));
    } else {
        rgb = hnShade(hnLinear(vec3(0.5)), n, p, light, 1.0, 0, sun, visibility);
    }
    surface = vec4(rgb, 1);
    fogged = vec4(hnAtmosphere(rgb, p, sun), 1);
}
