// Only exposed natural surfaces catch frost. Six-fold crystals grow along
// sheltered facets, thin out in direct sun and disappear inside buildings.
void hnFrost(vec3 p,vec3 face,float footprint,vec3 sun,float sky,inout vec3 base,inout vec3 n) {
    float cold=smoothstep(106.0,188.0,p.y);
    #if HN_BIOME_AIR == 1
        cold=max(cold,hnAlpineAir);
    #endif
    float mask=cold*smoothstep(0.63,0.97,sky)*smoothstep(-0.12,0.85,face.y)
              *(1.0-smoothstep(0.02,0.47,sun.y))*(1.0-smoothstep(0.035,0.14,footprint));
    if(mask<0.002) return;
    float patches=hnNoise(p.xz*0.81+vec2(p.y*0.39,p.y*0.17));
    vec2 q=p.xz*4.0+patches;
    vec2 g=fract(q)-0.5;
    float theta=6.2831853*hnHash(floor(q));
    vec2 d=vec2(cos(theta),sin(theta));
    g=mat2(d,vec2(-d.y,d.x))*g;
    vec2 a=abs(g);
    float branch=min(a.y,abs(dot(a,vec2(0.8660254,-0.5))));
    float ridge=(1.0-smoothstep(0.014,0.054+2.0*footprint,branch))
                *(1.0-smoothstep(0.08,0.44,length(g)))*(1.0-smoothstep(0.002,0.026,footprint));
    float cover=smoothstep(0.41,0.88,patches+0.31*ridge)*mask;
    base=mix(base,vec3(0.66,0.78,0.90),cover*(0.33+0.29*ridge));
    n=normalize(n+vec3(d.x,0.0,d.y)*cover*ridge*0.134);
}

vec3 hnPeakLight(vec3 p,vec3 n,vec3 sun,float sky,vec3 visibility,vec3 base) {
    // Highest ridges hold the last light as the valley slips into shade.
    float h=smoothstep(89.0,185.0,p.y);
    float evening=smoothstep(-0.065,0.014,sun.y)*(1.0-smoothstep(0.025,0.207,sun.y));
    float lit=smoothstep(0.65,0.98,sky)*h*evening*(1.0-rainStrength);
    float slope=max(0.0,dot(n,sun)*0.82+0.18*n.y);
    return base*visibility*(slope*lit)*vec3(1.18,0.334,0.15);
}

#if HN_BIOME_AIR == 1
float hnGrit(vec2 u) {
    float plume=smoothstep(0.53,0.95,hnNoise(u*vec2(0.37,1.7)));
    float lines=smoothstep(0.49,0.91,hnNoise(u*vec2(1.83,14.0)));
    return plume*lines;
}
// Small groups of grains skim the lee of exposed sand. Advect along
// sinuous streamlines in world space rather than sticking to a block UV.
vec3 hnSaltation(vec3 p,float footprint,float sky,vec3 sun,vec3 visibility) {
    float mask=hnDustAir*smoothstep(0.64,0.97,sky)*smoothstep(0.01,0.35,sun.y)
              *(1.0-rainStrength)*(1.0-smoothstep(0.028,0.13,footprint));
    if(mask<0.002) return vec3(0);
    vec2 q=mat2(0.8,-0.6,0.6,0.8)*p.xz;
    q.y+=0.61*hnNoise(q*0.48);
    float t=mod(frameTimeCounter,60.0);
    vec2 u=q-vec2(t*2.23,0);
    float grit=hnGrit(u);
    if(t>58.0) grit=mix(grit,hnGrit(u+vec2(60.0*2.23,0)),smoothstep(58.0,60.0,t));
    return vec3(0.42,0.265,0.119)*visibility*(mask*grit);
}
#endif
