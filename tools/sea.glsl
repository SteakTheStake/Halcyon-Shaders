#include "/lib/settings.glsl"
// This standalone pass has a screen snapshot but no neighborhood volume.
#undef HN_LOCAL_REFLECTIONS
#define HN_LOCAL_REFLECTIONS 0
#include "/lib/environment.glsl"
uniform vec3 waterTint;
uniform sampler2D colortex4;
uniform sampler2D depthtex1;
#include "/lib/reflection.glsl"
#include "/lib/water.glsl"
in vec2 texcoord;
layout(location=0) out vec4 colorOut;
layout(location=1) out float depthOut;
void main() {
    vec3 ray=normalize((gbufferProjectionInverse*vec4(texcoord*2.0-1.0,1,1)).xyz);
    vec3 point=ray*((63.875-cameraPosition.y)/min(ray.y,-0.00001));
    float depth=(10.0+1.0/point.z)/(10.0-1.0/far);
    depthOut=textureLod(depthtex1,texcoord,0.0).r;
    colorOut=textureLod(colortex4,texcoord,0.0);
    if(depth<depthOut && ray.y<0.0) {
        colorOut.rgb=hnWater(point,vec3(0,1,0),waterTint,vec2(0,1),
                        hnSunWorld(),hnCloudVisibility(point,hnSunWorld(),rainStrength,frameTimeCounter),texcoord,frameTimeCounter,rainStrength,false,true,vec2(0.0));
        depthOut=depth;
    }
}
