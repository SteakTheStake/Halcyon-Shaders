#ifndef HN_ORBIT_GLSL
#define HN_ORBIT_GLSL

// An orthographic model of the planet on the tangent plane of the sky.
// The visible faces point along the positive axes of the planet frame.
#if HN_SKY_SHAPE == 1
const float hnEdge = HN_BEVEL;
#else
const float hnEdge = 1.0;
#endif
const float hnCore = 1.0 - hnEdge;

// Radius of the scaled rounded square on whose boundary p lies. Solving
// for the corner circle keeps all rings concentric at any bevel setting.
float hnOrbit(vec2 p) {
#if HN_SKY_SHAPE == 1
    vec2 a = abs(p);
    float x = max(a.x, a.y);
    float y = min(a.x, a.y);
    if (y <= x * hnCore) return x;
    float l2 = dot(a, a);
    float gap = hnCore * (x - y);
    return l2 / (hnCore * (x + y) + sqrt(max(0.0, hnEdge * hnEdge * l2 - gap * gap)));
#else
    return length(p);
#endif
}

float hnRingBand(float r, float lo, float hi, float w) {
    return smoothstep(lo - w, lo + w, r) - smoothstep(hi - w, hi + w, r);
}

vec4 hnRings(float r, float w) {
    float inner = hnRingBand(r, 1.32, 1.63, w) * smoothstep(1.32, 1.59, r);
    float ice = hnRingBand(r, 1.674, 1.797, w)
              + 0.83 * hnRingBand(r, 1.825, 1.85, w)
              + 0.74 * hnRingBand(r, 2.265, 2.28, w);
    float gold = hnRingBand(r, 1.919, 2.106, w)
               + 0.88 * hnRingBand(r, 2.127, 2.16, w)
               + 0.68 * hnRingBand(r, 1.504, 1.52, w);
    // Integrate finer ringlets toward their mean as the pixel footprint grows.
    float fine = exp2(-46000.0 * w * w);
    float ripple = sin(87.0*r + 1.4*sin(15.0*r))*exp2(-2000.0*w*w);
    float grain = 0.72 + 0.15*ripple + 0.13*sin(251.0*r)*exp2(-17000.0*w*w)
                + fine*(0.075*sin(521.0*r)+0.07*sin(711.0*r+2.4*ripple));
    float fineGap = hnRingBand(r,1.982,1.994,w) + hnRingBand(r,1.732,1.744,w);
    float dust = hnRingBand(r,1.46,2.31,w)*(0.15+0.10*ripple);
    float depth = (0.35*inner + grain*(ice+gold) + dust)*(1.0-0.86*fineGap);
    // Optical depth and reflected light are separate. The least dense
    // material still lets the background show through between ringlets.
    float cover=1.0-exp2(-1.78*depth);
    vec3 tint=mix(vec3(0.19,0.22,0.27),vec3(0.47,0.36,0.24),smoothstep(1.46,2.06,r));
    tint=mix(tint,vec3(0.43,0.46,0.49),0.72*ice);
    float sediment=0.82+0.13*ripple+0.19*grain;
    return vec4(tint*cover*sediment,cover);
}

#if HN_ORBIT == 1
const vec3 hnPoleward=normalize(vec3(-1.0,0.52,-0.25));
const vec3 hnAcross=normalize(cross(hnPoleward,vec3(0.0,1.0,0.0)));
const vec3 hnUpright=cross(hnAcross,hnPoleward);
const mat2 hnRingTilt=mat2(0.97589745,-0.21822962,0.21822962,0.97589745);

// Use the same displacement for the moving key and its projected shadow.
// The five-minute path closes exactly twelve times per Iris clock cycle.
vec2 hnOrbitalOffset(float time) {
    float phase=mod(time,300.0)*(6.28318530718/300.0);
    return vec2(0.095*sin(phase),0.043*cos(phase));
}

vec3 hnGiantAxis(float time) {
    vec2 shift=hnOrbitalOffset(time);
    return normalize(hnPoleward+hnAcross*shift.x+hnUpright*shift.y);
}

// Orthographic shadow of the rings on the island belt. Project onto the
// mean orbital plane before translating it. Rotating the whole world about
// the origin would make the penumbra race across distant islands.
float hnIslandShade(vec3 world,float time) {
    vec3 p=world-vec3(0.0,64.0,0.0);
    vec2 uv=vec2(dot(p,hnAcross),dot(p,hnUpright))/84.0;
    vec2 q=hnRingTilt*(uv-1.28*hnOrbitalOffset(time));
    const vec2 front=normalize(vec2(0.43,1.0));
    vec2 disk=q.x*vec2(front.y,-front.x)-front*(q.y/0.39);
    // Tile beyond the last band. The border lies in fully clear space.
    disk=mod((disk+vec2(1.29,0.05))/HN_PLANET_SIZE+2.62,5.24)-2.62;
    float r=hnOrbit(disk);
    if(r<1.27 || r>2.36) return 0.0;
    return hnRings(r,0.035).a;
}

void hnOrbitLight(vec3 p,vec3 n,vec3 v,vec3 base,int kind,float time,
                  inout vec3 islandSky,inout vec3 direct) {
    float shadow=hnIslandShade(cameraPosition+p,time);
    direct*=1.0-0.91*shadow;
    islandSky*=mix(vec3(1.0),vec3(0.47,0.54,0.68),shadow);
    if(kind!=127) return;
    // Thin strata catch light at grazing angles. Limit the reflection to
    // light arriving from the sky so shaded stone cannot glow on its own.
    vec3 point=hnEffectPos(p);
    vec2 st=point.xz+vec2(0.61,-0.83)*point.y;
    float nearField=1.0-smoothstep(13.0,38.0,length(p));
    if(nearField<=0.0) return;
    float grain=hnNoise(st*3.76);
    float strata=hnNoise(st*vec2(0.57,1.4)+vec2(0.16*grain,0.0));
    float vein=1.0-smoothstep(0.012,0.085,abs(strata-0.52));
    float grazing=1.0-clamp(dot(n,v),0.0,1.0);
    vec3 nacre=mix(vec3(0.81,0.89,1.0),vec3(1.0,0.92,0.79),strata);
    float crystal=nearField*(0.19+0.59*vein+0.22*grain);
    vec3 sheen=islandSky*nacre*(0.035+0.43*grazing*grazing)*crystal;
    islandSky*=1.0+nearField*(0.18*(grain-0.50)-0.065*vein);
    direct+=sheen*sqrt(max(base,vec3(0.0)));
}
#endif
#endif
