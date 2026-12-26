#include "/lib/settings.glsl"
#include "/lib/environment.glsl"
#include "/lib/print.glsl"
#include "/lib/exposure_history.glsl"

uniform sampler2D colortex0;
uniform sampler2D colortex10;
uniform vec3 previousCameraPosition;
uniform mat4 gbufferPreviousModelView;
uniform float frameTime;
uniform int frameCounter;

#ifndef RGBA16F
const int RGBA16F=34842;
#endif
const int colortex10Format=RGBA16F;
const bool colortex10Clear=false;
const bool colortex0MipmapEnabled=true;
/* RENDERTARGETS: 10 */

void main() {
    float mip=log2(float(max(textureSize(colortex0,0).x,textureSize(colortex0,0).y)));
    float center=hnLuma(textureLod(colortex0,vec2(0.5),max(0.0,mip-2.0)).rgb);
    float field=hnLuma(textureLod(colortex0,vec2(0.5),mip).rgb);
    float target=hnMeterEV(center,field);
    vec4 old=texelFetch(colortex10,ivec2(0),0);
    vec3 facing=vec3(gbufferModelView[0].z,gbufferModelView[1].z,gbufferModelView[2].z);
    vec3 previousFacing=vec3(gbufferPreviousModelView[0].z,gbufferPreviousModelView[1].z,gbufferPreviousModelView[2].z);
    bool reset=frameCounter<2 || abs(old.a-0.625)>0.002 || isnan(old.r) ||
               abs(old.b-float(isEyeInWater))>0.01 ||
               length(cameraPosition-previousCameraPosition)>6.5 ||
               dot(facing,previousFacing)<0.64;
    float ev=hnAdaptExposure(target,old.r,frameTime,reset);
    gl_FragData[0]=vec4(ev,target,float(isEyeInWater),0.625);
}
