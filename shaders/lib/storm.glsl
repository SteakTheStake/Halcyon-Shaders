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
    int count=reflection ? 3 : min(7,2+HN_CLOUD_STEPS/2);
    float stride=(limit-22.0)/float(count);
    float column=0.0;
    for (int i=0;i<count;i++) {
        float t=22.0+(float(i)+0.5)*stride;
        float height=worldOrigin.y+ray.y*t;
        // Trace upwind to the approximate birth point under the deck.
        vec2 shift=wind*(height-372.0)*0.115;
        vec2 p=origin+(ray.xz*t+shift)*0.00565;
        vec2 q=hnRollUV(p,0.34,time);
        float cloud=0.56*hnNoise(p)+0.255*hnNoise(q)+0.0925;
        float density=smoothstep(0.048,0.285,cloud-hnCover(rain));
        float fringe=hnNoise(p*9.3+0.7*q);
        float streaks=hnNoise(p*28.0+1.6*fringe);
        density*=smoothstep(0.12,0.88,0.63*fringe+0.37*streaks);
        density*=1.0-smoothstep(340.0,425.0,height);
        column+=density*smoothstep(22.0,90.0,t);
    }
    float tau=column*stride*0.019*wet*nearFade;
    vec3 fill=hnSkyFill(sun,rain)*vec3(0.78,0.90,1.02);
    vec3 beam=hnDirectLight(sun,rain)*hnPhase(dot(ray,sun),0.69)*0.062;
    return mix(fill+beam,color,exp(-tau));
#else
    return color;
#endif
}
