#include "/lib/settings.glsl"
#include "/lib/environment.glsl"
uniform sampler2D depthtex0;
#if defined HN_OVERWORLD && defined DISTANT_HORIZONS
    #include "/lib/horizon_depth.glsl"
    uniform sampler2D dhDepthTex0;
#endif
uniform sampler2D colortex0;
#if defined HN_OVERWORLD && HN_WAVE_MESH > 0 && HN_SPINDRIFT == 1 && HN_DIAGNOSTIC == 0
    #include "/lib/spindrift.glsl"
#endif
#if HN_FILM == 1
const bool colortex0MipmapEnabled = true;
#endif
in vec2 texcoord;

// Weighted taps at multiple scales approximate a soft, broad lens response.
// Suppress ordinary diffuse midtones before integrating the stray light.
vec3 hnHot(vec2 uv,float level) {
    vec3 c=textureLod(colortex0,clamp(uv,0.0,1.0),level).rgb;
    float peak=max(c.r,max(c.g,c.b));
    return c*smoothstep(0.68,1.8,peak);
}
vec3 hnGlow(float level,float radius) {
    vec2 duv=radius/vec2(textureSize(colortex0,0));
    return (hnHot(texcoord+duv*vec2(0.88,0.44),level)
           +hnHot(texcoord-duv*vec2(0.88,0.44),level)
           +hnHot(texcoord+duv*vec2(0.44,-0.88),level)
           +hnHot(texcoord-duv*vec2(0.44,-0.88),level))*0.25;
}
/* RENDERTARGETS: 0 */
void main() {
    vec3 hdr=textureLod(colortex0,texcoord,0.0).rgb;
    if(HN_FILM == 1 && HN_GLARE>0.0) {
        float scale=clamp(float(textureSize(colortex0,0).y)/1080.0,0.5,3.0);
        float level=log2(scale);
        vec3 halo=hnGlow(level+2.1,3.5*scale)*0.38
                 +hnGlow(level+3.6,10.0*scale)*0.35
                 +hnGlow(level+5.0,25.0*scale)*0.27;
        hdr+=HN_GLARE*(halo-hdr*smoothstep(0.68,1.8,max(hdr.r,max(hdr.g,hdr.b))));
    }
    // Resolve haze at the depth of each visible surface before mixing silhouettes.
    float z=textureLod(depthtex0,texcoord,0.0).x;
    bool airHit=z<1.0;
    #if defined HN_OVERWORLD && defined DISTANT_HORIZONS
        vec3 lodView;
        if(hnDistantNearer(texcoord,z,textureLod(dhDepthTex0,texcoord,0.0).r,lodView)) {
            airHit=true;
            vec3 relative=(gbufferModelViewInverse*vec4(lodView,1.0)).xyz;
            hdr=hnAtmosphere(hdr,relative,hnSunWorld());
        } else
    #endif
    if(z<1.0 || isEyeInWater!=0) {
        vec4 p=gbufferProjectionInverse*vec4(texcoord*2.0-1.0,z*2.0-1.0,1.0);
        vec3 relative=(gbufferModelViewInverse*vec4(p.xyz/max(p.w,1e-6),1.0)).xyz;
        hdr=hnAtmosphere(hdr,relative,hnSunWorld());
    }
    #if defined HN_OVERWORLD && HN_WAVE_MESH > 0 && HN_SPINDRIFT == 1 && HN_DIAGNOSTIC == 0
        hdr=hnSpindrift(hdr,texcoord,z);
    #endif
    #if HN_DIAGNOSTIC == 20
        #if defined HN_OVERWORLD
            if (!airHit || isEyeInWater!=0) hdr=vec3(0.0);
        #else
            hdr=vec3(0.0);
        #endif
    #endif
    gl_FragData[0]=vec4(hdr,1.0);
}
