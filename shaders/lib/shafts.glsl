#if defined HN_LENS && HN_FLOOD_GI == 1 && HN_AIR_SAMPLES > 0
uniform sampler3D hnFloodMap;
// Integrate the propagated emitter field, already occluded by the world.
// Stop at the first visible surface, and taper before the volume boundary.
vec3 hnLampMist(vec3 ray, float dist, float wet) {
    if (dist<0.25 || HN_AERIAL_DEPTH<=0.0) return vec3(0.0);
    vec3 size=vec3(textureSize(hnFloodMap,0));
    vec3 origin=size*0.5+fract(cameraPosition);
    float span=min(dist-0.15,25.0);
    float stride=span/float(HN_AIR_SAMPLES);
    float density=mix(0.014,0.031,wet)*HN_AERIAL_DEPTH;
    vec3 glow=vec3(0.0);
    for (int i=0;i<HN_AIR_SAMPLES;i++) {
        float t=(float(i)+0.5)*stride;
        vec3 samplePos=origin+ray*t;
        vec3 gap=min(samplePos,size-samplePos);
        float edge=smoothstep(0.5,5.0,min(gap.x,min(gap.y,gap.z)));
        if (edge<=0.0) break;
        vec3 energy=textureLod(hnFloodMap,samplePos/size,0.0).rgb;
        glow+=energy*edge*exp(-density*t);
    }
    return glow*density*stride;
}
#endif

// Fraction of the visible air column in direct light. The shadow camera
// is orthographic, so two projections suffice for the complete segment.
float hnBeamAccess(vec3 p) {
    #if HN_AIR_SAMPLES > 0 && defined HN_LENS
        float d=length(p);
        if(HN_SHAFT_STRENGTH<=0.0 || d<0.70 || eyeBrightnessSmooth.y<4 || isEyeInWater!=0) return 1.0;
        float span=min(d-0.10,shadowDistance*0.84);
        vec3 a=hnShadowCoords(vec3(0.0));
        vec3 stepRay=hnShadowCoords(p*(span/d))-a;
        // Stable sub-step quadrature. No frame-varying noise in stills.
        float jitter=fract(52.982*fract(dot(gl_FragCoord.xy,vec2(0.06711,0.00584))));
        float invN=1.0/float(HN_AIR_SAMPLES);
        float lit=0.0;
        for(int i=0;i<HN_AIR_SAMPLES;++i) {
            float t=(float(i)+0.25+0.50*jitter)*invN;
            vec3 s=a+stepRay*t;
            float edge=max(max(abs(s.x-0.5),abs(s.y-0.5)),abs(s.z-0.5));
            float pass=textureLod(HN_SHADOW_COMPARE,vec3(clamp(s.xy,0.002,0.998),s.z-0.00004),0.0);
            lit+=mix(pass,1.0,smoothstep(0.46,0.49,edge));
        }
        return mix(1.0,lit*invN,span/d);
    #else
        return 1.0;
    #endif
}
