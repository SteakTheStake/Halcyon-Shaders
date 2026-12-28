#if HN_RAIN_CURTAINS == 1 && HN_CLOUD_STEPS > 0
float hnCloudVisibility(vec3 relative, vec3 sun, float rain, float time);

// Angular response of backlit drops, indexed by the cosine of distance
// from the antisolar point. Overlapping lobes stand in for the visible
// spectrum. The outer bow reverses the order and loses most of its light.
vec3 hnRainArc(float opposition) {
    vec3 primary=vec3(1.0)-smoothstep(vec3(0.0),vec3(0.019),
                                      abs(opposition-vec3(0.741,0.752,0.764)));
    vec3 secondary=vec3(1.0)-smoothstep(vec3(0.0),vec3(0.025),
                                        abs(opposition-vec3(0.630,0.613,0.595)));
    return primary+0.215*secondary;
}
#endif

// Approximate a slanted rain column under the same moving cloud deck
// used for shadows. Integrate a compact interval for distant precipitation.
// Avoid screen noise here, so a still frame and its reflection agree.
vec3 hnCurtain(vec3 color, vec3 ray, float distanceToHit, vec3 sun,
               float rain, float time, vec3 worldOrigin, bool reflection) {
#if HN_RAIN_CURTAINS == 1 && HN_CLOUD_STEPS > 0
    if (rain<0.01 || ray.y>0.94 || worldOrigin.y>=425.0 || distanceToHit<22.0) return color;
    float wet=smoothstep(0.16,0.85,rain);
    if (wet<=0.0) return color;
    float limit=min(230.0,distanceToHit);
    float nearFade=1.0-smoothstep(0.60,0.94,ray.y);
    vec2 wind=hnWind(time);
    vec2 origin=hnBankOrigin(worldOrigin.xz,time);
    int count=reflection ? max(3,HN_CLOUD_STEPS/4) : 2+HN_CLOUD_STEPS/2;
    float stride=(limit-22.0)/float(count);
    float column=0.0;
    float edgeColumn=0.0;
    float cover=hnCover(rain);
    for (int i=0;i<count;i++) {
        float t=22.0+(float(i)+0.5)*stride;
        float height=worldOrigin.y+ray.y*t;
        // Trace upwind to the approximate birth point under the deck.
        vec2 shift=wind*(height-372.0)*0.115;
        vec2 p=origin+(ray.xz*t+shift)*0.00565;
        vec2 q=hnRollUV(p,0.34,time);
        float cloud=0.56*hnNoise(p)+0.255*hnNoise(q)+0.0925;
        float density=smoothstep(0.048,0.285,cloud-cover);
        float fringe=hnNoise(p*9.3+0.7*q);
        float streaks=hnNoise(p*28.0+1.6*fringe);
        density*=smoothstep(0.12,0.88,0.63*fringe+0.37*streaks);
        density*=1.0-smoothstep(340.0,425.0,height);
        float mass=density*smoothstep(22.0,90.0,t);
        column+=mass;
        // Broken shoulders admit more light than the core of the squall.
        edgeColumn+=mass*(1.0-smoothstep(0.13,0.32,cloud-cover));
    }
    float tau=column*stride*0.019*wet*nearFade;
    vec3 fill=hnSkyFill(sun,rain)*vec3(0.78,0.90,1.02);
    float mu=dot(ray,sun);
    vec3 direct=hnDirectLight(sun,rain);
    vec3 beam=direct*hnPhase(mu,0.69)*0.062;
    // Terrain passes a shelter-weighted rain value. A dark entrance in
    // a downpour must never be mistaken for a break in the weather.
    float weather=max(rain,rainStrength);
    float window=smoothstep(0.03,0.21,sun.y)*(1.0-smoothstep(0.59,0.95,weather));
    if (window>0.0 && tau>0.0) {
        // Share the ground's projected cloud shadow at one representative
        // point along the slanted curtain, including on reflected rays.
        vec3 mid=(worldOrigin-cameraPosition)+ray*(0.5*(22.0+limit));
        float opening=hnCloudVisibility(mid,sun,weather,time);
        float shoulder=edgeColumn/max(column,0.001);
        float light=window*smoothstep(0.31,0.98,opening)*(0.38+0.62*shoulder);
        float forward=smoothstep(0.24,0.98,mu);
        beam+=direct*light*(0.12+0.57*forward*forward);
        if (mu < -0.57 && mu > -0.79) {
            // The space between the caustics receives less scattered light.
            float gap=smoothstep(0.632,0.661,-mu)*(1.0-smoothstep(0.709,0.74,-mu));
            fill*=1.0-0.26*gap*light;
            beam+=mix(direct,vec3(hnLuma(direct)),0.28)*hnRainArc(-mu)*(1.32*light);
        }
    }
    return mix(fill+beam,color,exp(-tau));
#else
    return color;
#endif
}
