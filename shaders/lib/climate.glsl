#ifndef HN_CLIMATE_GLSL
#define HN_CLIMATE_GLSL
// Iris resolves the IDs and smooths these disjoint weights once per frame.
// Unbound inputs (including the standalone studies) default to neutral.
#if HN_BIOME_AIR == 1 || HN_DIAGNOSTIC == 19
uniform float hnSeaAir, hnReefAir, hnDustAir;
uniform float hnMarshAir, hnPineAir, hnAlpineAir;
#endif

#if HN_DIAGNOSTIC == 19
uniform float hnSeaRaw, hnReefRaw, hnDustRaw;
uniform float hnMarshRaw, hnPineRaw, hnAlpineRaw;
vec3 hnClimateChart(vec2 uv) {
    // Top half shows the target. Bottom half shows the response.
    int column=min(int(uv.x*6.0),5);
    bool raw=uv.y>=0.5;
    vec3 a=raw ? vec3(hnSeaRaw,hnReefRaw,hnDustRaw) : vec3(hnSeaAir,hnReefAir,hnDustAir);
    vec3 b=raw ? vec3(hnMarshRaw,hnPineRaw,hnAlpineRaw) : vec3(hnMarshAir,hnPineAir,hnAlpineAir);
    float weight=column<3 ? a[column] : b[column-3];
    if (abs(uv.y-0.5)<0.002 || fract(uv.x*6.0)<0.008) return vec3(0.22);
    return vec3(clamp(weight,0.0,1.0));
}
#endif

#if HN_BIOME_AIR == 1
// The three coefficients describe reef, cold and silty water. The vertex
// color already blends at a shore. A neutral or missing tint selects none.
vec3 hnWaterTintWeights(vec3 tint) {
    float blue=clamp(tint.b,0.0,1.0);
    float ratio=tint.g/max(0.01,blue);
    float ocean=smoothstep(0.14,0.48,blue-tint.r)*(1.0-smoothstep(0.90,1.02,ratio));
    float silt=smoothstep(0.012,0.065,tint.g-blue)*smoothstep(0.008,0.072,tint.g-tint.r);
    return vec3(ocean*smoothstep(0.57,0.90,ratio),
                ocean*(1.0-smoothstep(0.37,0.515,ratio)),silt);
}
vec3 hnLocalWaterColor(vec3 lagoon,vec3 weights) {
    lagoon=mix(lagoon,vec3(0.010,0.421,0.455),weights.x);
    lagoon=mix(lagoon,vec3(0.014,0.143,0.182),weights.y);
    return mix(lagoon,vec3(0.099,0.146,0.063),weights.z);
}
vec3 hnWaterAttenuation(vec3 weights) {
    return vec3(1.0)+weights.x*vec3(0.04,-0.40,-0.54)
           +weights.y*vec3(0.41,0.72,0.61)+weights.z*vec3(0.24,1.55,4.40);
}

// Integrate max(0,1-x*x) over a segment for the low and high layers.
// Add the same epsilon to both lengths. The ratio stays exactly one for
// level rays inside the layer. Outside, the clipped polynomial is zero.
vec2 hnLayerMean(vec2 a,vec2 b) {
    vec2 u=clamp(a,-1.0,1.0), v=clamp(b,-1.0,1.0);
    vec2 covered=(abs(v-u)+1e-7)/(abs(b-a)+1e-7);
    // Subtract before scaling so a fully clipped interval evaluates to zero.
    return max(vec2(0.0),3.0-(u*u+u*v+v*v))*(covered/3.0);
}

// Integrate successive fixed distance intervals. A new opaque hit shortens
// the last interval without moving the noise samples in the previous ones.
float hnBankDepth(vec3 ray,float dist,vec3 worldOrigin,float time,float rain,vec3 sun) {
    if (dist<=4.0 || HN_AERIAL_DEPTH<=0.0) return 0.0;
    float lowSun=1.0-smoothstep(0.04,0.49,abs(sun.y));
    float damp=0.56+0.60*lowSun+0.42*rain;
    float dust=hnDustAir*(1.0-0.69*rain);
    float low=damp*(0.0048*hnSeaAir+0.011*hnMarshAir+0.0058*hnPineAir+
                    0.0055*hnAlpineAir)+0.0069*dust;
    float high=(0.013*hnAlpineAir+0.0046*hnPineAir+0.0037*hnSeaAir)
               *(0.64+0.85*rain+0.33*lowSun);
    if (low+high<0.00001) return 0.0;
    vec2 origin=hnBankOrigin(worldOrigin.xz,time);
    vec2 center=vec2(68.0+11.0*dust+9.0*hnAlpineAir,109.0+19.0*hnAlpineAir-9.0*rain);
    vec2 radius=vec2(10.0+5.0*hnSeaAir+21.0*dust+8.0*hnPineAir+10.0*hnAlpineAir,
                     16.0+10.0*hnAlpineAir+7.0*rain);
    // Noise can shift each layer by at most 0.87 * 0.5 radii. Once a ray
    // leaves the two expanded layers it can never encounter either again.
    vec2 reach=1.436*radius;
    float ceiling=max(center.x+reach.x,center.y+reach.y);
    float bottom=min(center.x-reach.x,center.y-reach.y);
    float remaining=ray.y>=0.0 ? ceiling-worldOrigin.y : worldOrigin.y-bottom;
    vec2 offset=(worldOrigin.y-center)/radius;
    vec2 slope=ray.y/radius;
    vec2 lengthInBank=vec2(0.0);
    float start=3.0;
    for(int i=0;i<3;i++) {
        if (dist<=start || abs(ray.y)*start>remaining) break;
        float end=i==0 ? 36.0 : (i==1 ? 101.0 : 230.0);
        float stop=min(end,dist);
        vec2 p=origin+ray.xz*((start+end)*0.002825);
        float broad=hnNoise(p*2.68);
        float strand=hnNoise(hnCloudTurn*p*3.35+vec2(0.0,2.7*broad));
        vec2 drift=vec2(broad-0.5,strand-0.5);
        vec2 off=offset-0.87*drift;
        vec2 mass=hnLayerMean(off+slope*start,off+slope*stop);
        vec2 gaps=smoothstep(vec2(0.20),vec2(0.82),vec2(0.68*broad+0.32*strand,0.73*strand+0.27*broad));
        lengthInBank+=mass*(stop-start)*(vec2(0.46,0.13)+gaps*vec2(1.04,1.77));
        start=end;
    }
    return HN_AERIAL_DEPTH*dot(lengthInBank,vec2(low,high))*smoothstep(4.0,24.0,dist);
}

vec3 hnBankLight(vec3 ray,vec3 sun,float rain,float visibility) {
    float dust=hnDustAir*(1.0-0.65*rain);
    vec3 fill=hnSkyFill(sun,rain);
    vec3 sky=mix(fill,vec3(hnLuma(fill)),0.51+0.33*dust);
    vec3 tint=vec3(1.0)+vec3(-0.17,0.0,-0.19)*hnMarshAir
                        +vec3(-0.10,0.02,0.06)*hnSeaAir
                        +vec3(0.36,-0.05,-0.45)*dust;
    vec3 key=sun.y<0.0 ? -sun : sun;
    float forward=hnPhase(dot(ray,key),0.70);
    vec3 beam=hnDirectLight(sun,rain)*visibility*(0.105+0.034*forward);
    return tint*(sky*mix(0.66,1.08,visibility)+beam);
}
#endif
#endif
