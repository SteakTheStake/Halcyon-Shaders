#include "/lib/settings.glsl"
#include "/lib/environment.glsl"
#include "/lib/edges.glsl"
#include "/lib/focus.glsl"
#include "/lib/print.glsl"
#include "/lib/face_normal.glsl"
uniform sampler2D colortex0;
uniform sampler2D colortex5;
#if HN_DIAGNOSTIC >= 5 && HN_DIAGNOSTIC <= 16
uniform sampler2D colortex4;
#endif
uniform sampler2D depthtex0;
#if HN_METER == 3
uniform sampler2D colortex10;
#endif
in vec2 texcoord;

#if HN_METER == 1
const bool colortex0MipmapEnabled = true;
#endif

void main() {
    vec2 lensUV=hnLensUV(texcoord);
    vec3 scene=textureLod(colortex0,lensUV,0.0).rgb;
    #if HN_DIAGNOSTIC == 19
        #ifdef HN_OVERWORLD
            gl_FragColor=vec4(hnClimateChart(texcoord),1.0);
        #else
            gl_FragColor=vec4(0.0,0.0,0.0,1.0);
        #endif
    #elif HN_DIAGNOSTIC == 17 || HN_DIAGNOSTIC == 18 || HN_DIAGNOSTIC == 20
        gl_FragColor=vec4(scene,1.0);
    #elif HN_DIAGNOSTIC >= 5 && HN_DIAGNOSTIC <= 16
        // The frozen opaque snapshot precedes translucent draws, haze and film.
        vec3 signal=max(vec3(0.0),texelFetch(colortex4,ivec2(gl_FragCoord.xy),0).rgb);
        #if HN_DIAGNOSTIC == 6 || HN_DIAGNOSTIC == 7 || HN_DIAGNOSTIC == 8 || HN_DIAGNOSTIC == 10
            // Fixed display mapping for HDR terms, with no camera adaptation.
            signal=sqrt(signal/(signal+0.25));
        #endif
        gl_FragColor=vec4(signal,1.0);
    #elif HN_DIAGNOSTIC == 2
        float face=textureLod(colortex5,texcoord,0.0).a;
        vec3 normal=face < 0.08 ? vec3(0.0) : hnBlockNormal(face)*0.5+0.5;
        gl_FragColor=vec4(normal,1.0);
    #elif HN_DIAGNOSTIC == 3
        float z=textureLod(depthtex0,texcoord,0.0).r;
        vec4 point=gbufferProjectionInverse*vec4(texcoord*2.0-1.0,z*2.0-1.0,1.0);
        float distance=max(0.0,-point.z/max(point.w,1e-6));
        float displayDepth=z>=1.0 ? 0.0 : 1.0-clamp(log2(1.0+distance)/8.0,0.0,1.0);
        gl_FragColor=vec4(vec3(displayDepth),1.0);
    #elif HN_DIAGNOSTIC == 4
        float level=hnLuma(max(vec3(0),scene));
        vec3 heat=mix(vec3(0.06,0.13,0.5),vec3(0.1,0.75,0.52),smoothstep(0.03,0.45,level));
        heat=mix(heat,vec3(1.0,0.63,0.09),smoothstep(0.5,1.5,level));
        heat=mix(heat,vec3(1.0,0.10,0.04),smoothstep(1.5,5.0,level));
        gl_FragColor=vec4(heat*min(1.0,0.25+5.0*level),1.0);
    #else
        float meterEV=0.0;
        #if HN_METER == 1
            float screenLevel=log2(float(max(textureSize(colortex0,0).x,textureSize(colortex0,0).y)));
            float center=hnLuma(textureLod(colortex0,vec2(0.5),max(0.0,screenLevel-2.0)).rgb);
            float field=hnLuma(textureLod(colortex0,vec2(0.5),screenLevel).rgb);
            meterEV=hnMeterEV(center,field);
        #elif HN_METER == 3
            meterEV=texelFetch(colortex10,ivec2(0),0).r;
        #endif
        scene=hnLensColor(colortex0,lensUV,scene);
        if(HN_EDGE_AA>0.0) scene=hnEdgeResolve(colortex0,depthtex0,lensUV,scene,HN_EDGE_AA);
        if(HN_FILM == 1 && HN_APERTURE>0.0) scene=hnFocusResolve(colortex0,depthtex0,lensUV,scene);
        gl_FragColor=vec4(hnPrint(scene,gl_FragCoord.xy,floor(frameTimeCounter*24.0),meterEV),1.0);
    #endif
}
