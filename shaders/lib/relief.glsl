// Analytic derivative of a continuous lattice height. Sampling fades out
// before a pore becomes smaller than a pixel.
vec2 hnReliefSlope(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    vec2 a=f*f*(3.0-2.0*f);
    vec2 d=6.0*f*(1.0-f);
    float n00=hnHash(i);
    float n10=hnHash(i+vec2(1,0));
    float n01=hnHash(i+vec2(0,1));
    float n11=hnHash(i+vec2(1,1));
    return d*vec2(mix(n10-n00,n11-n01,a.y),mix(n01-n00,n11-n10,a.x));
}

vec3 hnNaturalNormal(vec3 position,vec3 normal,float footprint,bool sediment) {
    vec3 alignment=abs(normal);
    vec3 u=alignment.x>max(alignment.y,alignment.z) ? vec3(0,0,1) : vec3(1,0,0);
    vec3 v=alignment.y>max(alignment.x,alignment.z) ? vec3(0,0,1) : vec3(0,1,0);
    vec3 p=hnEffectPos(position);
    vec2 uv=vec2(dot(p,u),dot(p,v));
    float broad=1.0-smoothstep(0.065,0.36,footprint);
    float fine=1.0-smoothstep(0.019,0.11,footprint);
    float amplitude=sediment ? 0.065 : 0.15;
    vec2 slope=hnReliefSlope(uv*3.9)*broad*amplitude;
    #if HN_WAVE_LAYERS >= 4
        slope+=hnReliefSlope(uv*12.4+16.7)*fine*(sediment ? 0.077 : 0.093);
    #endif
    vec3 variation=u*slope.x+v*slope.y;
    variation-=normal*dot(normal,variation);
    return normalize(normal-variation);
}
