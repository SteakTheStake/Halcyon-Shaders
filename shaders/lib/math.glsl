#if defined HN_STYLE && HN_STYLE == 0 && (HN_GRID == 0 || HN_GRID > 16)
    #define HN_SURFACE_GRID 16
#else
    #define HN_SURFACE_GRID HN_GRID
#endif
const vec2 hnLatticeScale=vec2(0.31830989,0.27182818);

float hnFoldedHash(vec2 u) {
    float k = dot(u+17.35,u.yx+0.031);
    return fract((u.x+k)*(u.y+2.73*k));
}

float hnHash(vec2 p) {
    return hnFoldedHash(fract(p*hnLatticeScale));
}

float hnNoise(vec2 p) {
    vec2 b=floor(p), a=fract(p);
    a=a*a*(3.0-2.0*a);
    // Each cell has only two distinct coordinates on each axis. Fold them
    // once and reuse the same values at both ends of every shared edge.
    vec4 r=fract(vec4(b,b+1.0)*hnLatticeScale.xyxy);
    vec2 left=vec2(hnFoldedHash(r.xy),hnFoldedHash(r.xw));
    vec2 right=vec2(hnFoldedHash(r.zy),hnFoldedHash(r.zw));
    vec2 rows=mix(left,right,a.x);
    return mix(rows.x,rows.y,a.y);
}

// An optional transit on one new-moon day in a 32-day cycle. Signed disk
// offset is shared by the occulting limb and terrestrial light response.
#if HN_ECLIPSE == 1 && defined HN_OVERWORLD
uniform int worldDay;
uniform int worldTime;
#endif
float hnSolarOffset() {
    #if HN_ECLIPSE == 1 && defined HN_OVERWORLD
        return (worldDay % 32)==4 ? (float(worldTime)-6000.0)/390.0 : 4.0;
    #elif HN_ECLIPSE == 2
        return -0.74;
    #elif HN_ECLIPSE == 3
        return 0.0;
    #else
        return 4.0;
    #endif
}
float hnSolarCoverage() {
    float d=clamp((abs(hnSolarOffset())-0.044)*0.5,0.0,1.0);
    if(d<=0.0) return 1.0;
    if(d>=1.0) return 0.0;
    return (2.0/3.14159265)*(acos(d)-d*sqrt(max(0.0,1.0-d*d)));
}
float hnDay(vec3 sun) { return smoothstep(-0.16,0.29,sun.y); }

// Relative daylight. Axial white diffuse response is 1.75 under a high sun.
// A finite air column at the horizon keeps extinction and its slope bounded.
float hnAirMass(vec3 sun) {
    float h=max(0.0,sun.y);
    return inversesqrt(h*h+0.0025);
}
// The warm part of a day extends beyond the short twilight interval.
// A smooth solar-height window keeps the moon and high noon neutral.
float hnLateSun(vec3 sun) {
    return smoothstep(-0.13,0.105,sun.y)*(1.0-smoothstep(0.16,0.72,sun.y));
}
vec3 hnSunTint(vec3 sun) {
    float air=max(0.0,hnAirMass(sun)-1.0);
    vec3 tint=vec3(1.0,0.946,0.853)*exp(-air*vec3(0.0,0.072,0.153));
    return tint*mix(vec3(1.0),vec3(1.32,0.98,0.59),hnLateSun(sun));
}
vec3 hnDirectLight(vec3 sun,float rain) {
    float beam=1.75*exp(-0.048*max(0.0,hnAirMass(sun)-1.0));
    // Ease the warmer direct beam over a wider elevation interval. At
    // the horizon a small angle change must not flash on vertical faces.
    vec3 solar=hnSunTint(sun)*(beam*smoothstep(0.0,0.195,sun.y));
    vec3 lunar=vec3(0.038,0.064,0.115)*smoothstep(0.0,0.32,-sun.y);
    #if HN_ECLIPSE > 0 && defined HN_OVERWORLD
        solar*=1.0-0.998*hnSolarCoverage();
    #endif
    return (solar+lunar)*exp(-rain*(1.25+2.4*rain));
}
vec3 hnSkyFill(vec3 sun,float rain) {
    float day=hnDay(sun);
    float dusk=smoothstep(-0.18,0.015,sun.y)*(1.0-smoothstep(0.04,0.44,sun.y));
    vec3 radiance=mix(vec3(0.013,0.026,0.061),vec3(0.205,0.322,0.51),day);
    radiance*=mix(vec3(1.0),vec3(1.04,0.79,0.78),hnLateSun(sun));
    radiance=mix(radiance,vec3(0.22,0.151,0.191),dusk*0.77);
    vec3 cloud=mix(vec3(0.009,0.016,0.031),vec3(0.144,0.194,0.233),day);
    #if HN_ECLIPSE > 0 && defined HN_OVERWORLD
        float e=hnSolarCoverage()*smoothstep(0.0,0.16,sun.y);
        radiance*=mix(vec3(1.0),vec3(0.044,0.073,0.138),e*e);
    #endif
    return mix(radiance,cloud,rain);
}
vec3 hnBlockLight(float level) {
    // Convert the voxel light ramp to an approximate lamp distance.
    // The emitter has finite area and the last few light levels fade out.
    float radius=15.0*(1.0-clamp(level,0.0,1.0));
    return vec3(2.28,1.07,0.405)*smoothstep(0.0,0.64,level)/(1.0+0.215*radius*radius);
}
vec3 hnEffectPos(vec3 relative) {
    vec3 p=cameraPosition+relative;
    #if HN_SURFACE_GRID > 0
        // Move rounding into camera-relative space before restoring the origin.
        vec3 grid=(relative+fract(cameraPosition))*float(HN_SURFACE_GRID);
        p=relative+(0.5-fract(grid))/float(HN_SURFACE_GRID)+cameraPosition;
    #endif
    return p;
}
vec3 hnLinear(vec3 c) {
    c=max(c,vec3(0.0));
    return mix(c/12.92,pow((c+0.055)/1.055,vec3(2.4)),step(vec3(0.04045),c));
}
float hnLuma(vec3 c) { return dot(c,vec3(0.2126,0.7152,0.0722)); }
