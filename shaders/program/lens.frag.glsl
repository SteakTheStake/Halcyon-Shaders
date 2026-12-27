#include "/lib/settings.glsl"
#include "/lib/environment.glsl"
uniform sampler2D depthtex0;
#if defined HN_OVERWORLD && defined DISTANT_HORIZONS
    #include "/lib/horizon_depth.glsl"
    uniform sampler2D dhDepthTex0;
#endif
uniform sampler2D colortex0;
#include "/lib/flare.glsl"
#if defined HN_NETHER && HN_THERMAL > 0 && HN_DIAGNOSTIC == 0
    #include "/lib/refraction_heat.glsl"
#endif
#if defined HN_OVERWORLD && HN_BIOME_AIR == 1 && HN_TERRAIN_AIR == 1 && HN_DIAGNOSTIC == 0
    #include "/lib/desert.glsl"
#endif
#if HN_MOTES > 0 && HN_DIAGNOSTIC == 0 && (defined HN_OVERWORLD || (defined HN_NETHER && HN_THERMAL > 0))
    #include "/lib/motes.glsl"
#endif
#if defined HN_OVERWORLD && HN_WAVE_MESH > 0 && HN_SPINDRIFT == 1 && HN_DIAGNOSTIC == 0
    #include "/lib/spindrift.glsl"
#endif
#if HN_FILM == 1
const bool colortex0MipmapEnabled = true;
#endif
in vec2 texcoord;

// Weighted taps at multiple scales approximate a soft, broad lens response.
// Suppress ordinary diffuse midtones before integrating the stray light.
vec3 hnBrightSource(vec3 c) {
    float peak=max(c.r,max(c.g,c.b));
    // Mip filtering can carry a dark neighbour's red into a saturated
    // blue highlight. Suppress that floor before measuring film exposure.
    return c*smoothstep(0.022,0.070,c)*smoothstep(0.82,1.76,peak);
}
vec3 hnHot(vec2 uv,float level) {
    return hnBrightSource(textureLod(colortex0,clamp(uv,0.0,1.0),level).rgb);
}
vec3 hnGlow(float level,float radius) {
    vec2 duv=radius/vec2(textureSize(colortex0,0));
    return (hnHot(texcoord+duv*vec2(0.88,0.44),level)
           +hnHot(texcoord-duv*vec2(0.88,0.44),level)
           +hnHot(texcoord+duv*vec2(0.44,-0.88),level)
           +hnHot(texcoord-duv*vec2(0.44,-0.88),level))*0.25;
}
vec3 hnDevelopGlow(vec3 hdr) {
    if(HN_FILM == 1 && HN_GLARE>0.0) {
        float scale=clamp(float(textureSize(colortex0,0).y)/1080.0,0.5,3.0);
        float level=log2(scale);
        vec3 core=hnGlow(level+1.58,2.45*scale);
        vec3 skirt=hnGlow(level+3.13,8.0*scale);
        vec3 veil=hnGlow(level+5.0,25.0*scale);
        vec3 source=hnBrightSource(hdr);
        vec3 spread=core*0.52+skirt*0.31+veil*0.17-source;
        #if HN_STOCK == 1 || HN_STOCK == 2
            // Film backing returns longer wavelengths farther into a
            // silhouette. Keep the outer veil neutral. A cool sky without
            // red exposure cannot leave an orange rim around a tree.
            float edge=smoothstep(0.045,0.42,core.r-source.r)
                      *(1.0-smoothstep(0.06,0.78,hnLuma(hdr)));
            spread+=edge*(core*vec3(0.30,-0.041,-0.19)
                         +skirt*vec3(0.24,-0.042,-0.12));
        #endif
        // A soft knee on light entering the shadow protects the dark
        // shapes next to the solar disk. Preserve the direct highlight.
        vec3 incoming=max(spread,vec3(0.0));
        float radiance=hnLuma(incoming);
        float excess=max(0.0,radiance-0.38);
        float scatter=1.0-excess*excess/(max(0.38,radiance)*(1.18+excess));
        hdr+=HN_GLARE*(min(spread,vec3(0.0))+incoming*scatter);
    }
    return hdr;
}
/* RENDERTARGETS: 0 */
void main() {
    float z=textureLod(depthtex0,texcoord,0.0).x;
    vec3 source=textureLod(colortex0,texcoord,0.0).rgb;
    #if defined HN_OVERWORLD && HN_BIOME_AIR == 1 && HN_TERRAIN_AIR == 1 && HN_DIAGNOSTIC == 0
        source=hnMirage(source,texcoord,z);
    #endif
    #if defined HN_NETHER && HN_THERMAL > 0 && HN_DIAGNOSTIC == 0
        source=hnHeatRefraction(source,texcoord,z);
    #endif
    vec3 hdr=hnDevelopGlow(source);
    // Resolve haze at the depth of each visible surface before mixing silhouettes.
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
    #if HN_MOTES > 0 && HN_DIAGNOSTIC == 0 && (defined HN_OVERWORLD || (defined HN_NETHER && HN_THERMAL > 0))
        vec4 endpoint=gbufferProjectionInverse*vec4(texcoord*2.0-1.0,z*2.0-1.0,1.0);
        vec3 reach=(gbufferModelViewInverse*vec4(endpoint.xyz/max(1e-6,endpoint.w),1.0)).xyz;
        hdr=hnAirParticles(hdr,reach/max(0.001,length(reach)),length(reach),hnSunWorld());
    #endif
    hdr+=hnSolarFlare(texcoord);
    gl_FragData[0]=vec4(hdr,1.0);
}
