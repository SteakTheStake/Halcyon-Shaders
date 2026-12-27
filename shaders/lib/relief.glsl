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

// Packed and blue ice are opaque. Approximate the color of light returning
// through dense ice, with a shorter path in frosty caps and pale fractures.
// Use one world projection across adjoining blocks, including exposed edges.
void hnGlacier(vec3 position,vec3 face,float footprint,inout vec3 base,
               out vec3 normal,out vec4 optical,out float transmission) {
    vec3 p=hnEffectPos(position);
    vec2 sheet=vec2(p.x+0.63*p.z-0.14*p.y,p.y+0.17*p.x-0.24*p.z);
    float fold=hnNoise(sheet*vec2(0.173,0.253));
    float vein=hnNoise(sheet*vec2(0.61,1.23)+vec2(fold,1.85*fold));
    float width=max(0.045,0.62*footprint);
    float fracture=(1.0-smoothstep(0.0,width,abs(vein-0.51)))
                  *min(1.0,0.045/width)*(1.0-smoothstep(0.15,0.65,footprint));
    // The lighter parts of the block texture retain more trapped air.
    float pale=smoothstep(0.14,0.71,hnLuma(base));
    float frost=clamp(0.54*max(0.0,face.y)+0.40*smoothstep(0.25,0.83,fold)
                      +0.43*fracture+0.23*pale-0.15,0.0,1.0);
    float path=(1.0-frost)*(1.18-0.53*vein);
    vec3 body=base*exp(-vec3(1.66,0.20,0.15)*path);
    body.g+=0.19*base.b*path;
    vec3 rim=mix(base,vec3(hnLuma(base)),0.68)*1.28;
    base=clamp(mix(body,rim,frost),0.0,1.0);
    vec2 relief=hnReliefSlope(sheet*2.7);
    vec3 slope=vec3(relief.x+0.17*relief.y,relief.y-0.14*relief.x,0.63*relief.x-0.24*relief.y);
    float strength=(0.038+0.058*fracture)*(1.0-smoothstep(0.05,0.29,footprint));
    normal=normalize(face-strength*(slope-face*dot(face,slope)));
    optical=vec4(vec3(0.019),mix(0.16,0.52,frost));
    transmission=(1.0-frost)*0.46;
}
