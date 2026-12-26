#include "/lib/settings.glsl"
#include "/lib/environment.glsl"
#include "/lib/face_normal.glsl"

uniform sampler2D depthtex1;
uniform sampler2D colortex5;
uniform sampler2D colortex6;
in vec2 texcoord;
#ifndef RG16F
const int RG16F=33327;
#endif
const int colortex7Format=RG16F;
/* RENDERTARGETS: 7 */

vec3 hnContactPoint(vec2 uv, float depth) {
    vec4 point=gbufferProjectionInverse*vec4(uv*2.0-1.0,depth*2.0-1.0,1.0);
    return point.xyz/max(point.w,1e-6);
}

void main() {
    // Match depth, normal and direct light to the same full-resolution pixel
    // even when the contact target runs at 50% or 75%.
    ivec2 size=textureSize(depthtex1,0);
    ivec2 pixel=clamp(ivec2(texcoord*vec2(size)),ivec2(0),size-1);
    vec2 center=(vec2(pixel)+0.5)/vec2(size);
    float depth=texelFetch(depthtex1,pixel,0).r;
    vec3 point=hnContactPoint(center,depth);
    float shade=0.0;
#if HN_CONTACT_SHADOWS == 1
    vec4 material=texelFetch(colortex5,pixel,0);
    if (depth<1.0 && point.z>-46.0 && material.a>0.08
        && hnLuma(texelFetch(colortex6,pixel,0).rgb)>0.014) {
        vec3 normal=mat3(gbufferModelView)*hnBlockNormal(material.a);
        vec3 sun=hnSunWorld();
        vec3 ray=mat3(gbufferModelView)*(sun.y>=0.0 ? sun : -sun);
        vec3 start=point+normal*0.035;
        vec2 focal=0.5/vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
        const int sampleCount=7;
        for (int i=0;i<sampleCount;++i) {
            float fraction=(float(i)+0.5)/float(sampleCount);
            float distance=0.045+fraction*fraction*1.35;
            vec3 at=start+ray*distance;
            if (at.z>=-0.06) break;
            vec2 uv=0.5-focal*at.xy/at.z;
            if (any(lessThan(uv,vec2(0.002))) || any(greaterThan(uv,vec2(0.998)))) break;
            ivec2 tap=ivec2(uv*vec2(size));
            float donor=texelFetch(depthtex1,tap,0).r;
            if (donor>=1.0) continue;
            vec3 obstacle=hnContactPoint((vec2(tap)+0.5)/vec2(size),donor);
            // A grazing ray may cross the depth of a neighboring pixel on
            // the same surface. Only geometry above the receiver can block it.
            float rise=dot(obstacle-point,normal);
            float difference=obstacle.z-at.z;
            float hit=smoothstep(0.018,0.045,difference)*
                      (1.0-smoothstep(0.11,0.24,difference));
            shade=max(shade,smoothstep(0.005,0.026,rise)*hit*(1.0-0.48*fraction));
        }
        shade*=1.0-smoothstep(29.0,46.0,-point.z);
    }
#endif
    gl_FragData[0]=vec4(shade,depth<1.0 ? min(65500.0,-point.z) : 65500.0,0,1);
}
