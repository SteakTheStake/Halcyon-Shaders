#ifndef HN_SURF_GLSL
#define HN_SURF_GLSL

// A gradient of smooth value noise. Using the two derivatives of one
// height field keeps the glitter coherent as the viewer crosses a ripple.
vec2 hnSurfaceGradient(vec2 p) {
    vec2 cell=floor(p), f=fract(p);
    vec2 w=f*f*(3.0-2.0*f);
    float a=hnHash(cell), b=hnHash(cell+vec2(1,0));
    float c=hnHash(cell+vec2(0,1)), d=hnHash(cell+vec2(1,1));
    return 6.0*f*(1.0-f)*vec2(mix(b-a,d-c,w.y),mix(c-a,d-b,w.x));
}

// Decimeter chop and centimeter ripples slide at different speeds
// along a bent front. Suppress unresolved frequencies before sampling.
vec2 hnCapillaries(vec2 p,float t,float footprint,vec2 tilt,float wind) {
    vec2 q=p+0.19*tilt;
    vec2 streak=vec2(dot(q,vec2(0.87,0.49)),dot(q,vec2(-0.49,0.87)));
    vec2 field=streak*vec2(4.8,2.8)-vec2(1.92,0.36)*t;
    vec2 coarse=hnSurfaceGradient(field);
    // Gradients are measured in lattice cells. Weight the shorter axis
    // more strongly so glints break across the wind-facing slopes.
    vec2 waves=coarse*vec2(0.113,0.066)/(1.0+95.0*footprint*footprint);
    #if HN_WAVE_LAYERS >= 3
        vec2 finer=hnSurfaceGradient(streak.yx*vec2(6.2,9.7)+0.42*coarse+vec2(1.08,-3.38)*t);
        waves+=finer.yx*vec2(0.094,0.060)/(1.0+440.0*footprint*footprint);
    #endif
    #if HN_WAVE_LAYERS >= 5
        vec2 tiny=hnSurfaceGradient(streak*18.6+0.37*finer.yx+vec2(-4.28,2.11)*t);
        waves+=tiny*(0.065/(1.0+1720.0*footprint*footprint));
    #endif
    #if HN_WAVE_LAYERS >= 6
        waves+=hnSurfaceGradient(streak*31.7+0.43*tiny-vec2(4.51,2.12)*t)
              *(0.046/(1.0+4300.0*footprint*footprint));
    #endif
    return mat2(0.87,0.49,-0.49,0.87)*waves*(HN_CAPILLARY*wind);
}

// Nearest two seeds delimit a thin film of foam. Turbulent warping
// breaks the boundaries up into tendrils instead of regular polygons.
float hnFoamFilm(vec2 p) {
    vec2 id=floor(p), f=fract(p);
    vec2 nearest=vec2(6.0);
    for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++) {
        vec2 cell=vec2(x,y);
        vec2 center=vec2(hnHash(id+cell),hnHash(id+cell+vec2(17.81,53.31)));
        vec2 d=cell+0.12+0.76*center-f;
        float r=dot(d,d);
        nearest.y=min(nearest.y,max(r,nearest.x));
        nearest.x=min(nearest.x,r);
    }
    return sqrt(nearest.y)-sqrt(nearest.x);
}

// Return the diffuse surface cover, bubble cloud and broken crest mask.
// Deep swells break under compression. A solid bank increases turnover
// even when the actual vertex is held at its undisturbed level.
vec3 hnSeaFoam(vec2 p,float time,float footprint,vec2 tilt,float head,
               float curl,float coast,float sea,float wind,float rain) {
    float amount=min(1.0,HN_WAVE_STRENGTH)*HN_FOAM;
    float resolve=1.0-smoothstep(0.10,0.55,footprint);
    if(amount<=0.0 || resolve*wind<0.001) return vec3(0.0);
    vec2 adv=p-vec2(0.24,0.092)*time;
    vec2 warp=vec2(hnNoise(adv*0.59),hnNoise(adv.yx*0.68+17.6))-0.5;
    vec2 q=adv+0.74*warp+0.33*tilt;
    float band=hnNoise(q*1.18+vec2(-0.12,0.28)*time);
    float rough=hnNoise(q*3.29+vec2(0.35,-0.19)*time+warp);
    float energy=0.80*head+0.22*curl+0.19*(band-0.5)+0.13*(rough-0.5);
    float bias=0.095*rain+0.070*(amount-1.0)+0.047*max(HN_WAVE_STRENGTH-1.0,0.0);
    float activeSea=smoothstep(0.23-bias,0.76-bias,energy)*sea;
    float breaker=smoothstep(0.57-bias,0.90-bias,energy)*sea;
    float rim=coast*smoothstep(0.10,0.73,band+0.28*head);
    float churn=clamp(max(activeSea,1.27*rim)*amount,0.0,1.0)*wind;
    if(churn<=0.001) return vec3(0.0);
    vec2 turbulence=adv*10.7+0.9*warp+vec2(0.17,0.32)*time;
    float grit=hnNoise(turbulence);
    float eddy=hnNoise(turbulence.yx*0.86+9.76-0.37*time);
    vec2 sheets=q+0.31*vec2(rough-band,rough+band-1.0)+0.16*(vec2(grit,eddy)-0.5);
    // Finer filaments peel from one side of the front. Their scale falls
    // below the coarse surface grid, so fade them into broader patches.
    float flecks=0.5;
    float fine=1.0-smoothstep(0.014,0.064,footprint);
    #if HN_WAVE_LAYERS >= 4
        vec2 tendril=vec2(hnNoise(sheets*23.4+vec2(0.66,-0.37)*time),
                           hnNoise(sheets.yx*31.9-vec2(0.26,-0.53)*time));
        sheets+=0.061*fine*(tendril-0.5);
        flecks=mix(0.5,dot(tendril,vec2(0.57,0.43)),fine);
    #endif
    // Stretch the film along the breaking front. Keep irregular openings
    // through the sunlit crest, even where the bubble cloud is dense.
    vec2 front=mat2(0.87,-0.49,0.49,0.87)*sheets;
    float film=hnFoamFilm(front*vec2(2.04,1.04));
    float width=(0.016+0.072*churn+0.036*breaker)*(0.39+1.22*eddy);
    float aa=clamp(1.16*footprint,0.017,0.21);
    float thread=1.0-smoothstep(width-aa,width+aa,film);
    float scatter=0.28*band+0.36*rough+0.36*grit+0.37*(flecks-0.5);
    float fill=smoothstep(0.73,0.98,scatter+0.22*breaker+0.18*rim+0.075*churn);
    float cover=smoothstep(0.21,0.54,scatter+0.09*(eddy-0.5))*thread;
    float bubbles=smoothstep(0.64,0.88,0.73*flecks+0.27*grit+0.10*breaker);
    cover=max(cover,bubbles*(1.0-smoothstep(0.0,0.58,film)));
    #if HN_WAVE_LAYERS >= 4
        // Small air pockets puncture dense foam, with loose droplets just
        // off the threads. Use local drift here so the smallest bubbles
        // don't stretch with the large domain warp at grazing angles.
        float detail=1.0-smoothstep(0.006,0.023,footprint);
        vec2 fizz=adv*59.0+1.65*vec2(grit,eddy)+vec2(-0.93,1.14)*time;
        float air=hnNoise(fizz);
        float holes=smoothstep(0.61,0.92,air);
        float droplets=1.0-smoothstep(0.05,0.22,air);
        float loose=detail*droplets*(0.22+0.59*breaker+0.18*rim);
        cover=mix(max(cover,fill),1.0,loose)*(1.0-0.47*detail*holes);
    #else
        cover=max(cover,fill);
    #endif
    // Subpixel threads merge into torn banks. Retain the slower drift
    // of the large patches without carrying the finest noise into the fog.
    float bank=0.11+0.22*band+0.37*smoothstep(0.48,0.90,0.64*rough+0.36*band+0.17*breaker);
    cover=mix(cover,bank,smoothstep(0.06,0.22,footprint));
    float cloud=churn*(0.11+0.42*scatter+0.22*cover);
    return vec3(cover*churn,cloud,breaker*wind*min(1.0,amount))*resolve;
}
#endif
