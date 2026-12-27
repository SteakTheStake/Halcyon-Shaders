vec3 hnLandPos(vec3 relative) {
    #if HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
        return cameraPosition+relative;
    #else
        return hnEffectPos(relative);
    #endif
}
// Analytic derivative of a continuous lattice height. Sampling fades out
// before a pore becomes smaller than a pixel.
vec3 hnHeightSlope(vec2 p) {
    vec2 i=floor(p), f=fract(p);
    vec2 a=f*f*(3.0-2.0*f);
    vec2 d=6.0*f*(1.0-f);
    float n00=hnHash(i);
    float n10=hnHash(i+vec2(1,0));
    float n01=hnHash(i+vec2(0,1));
    float n11=hnHash(i+vec2(1,1));
    float height=mix(mix(n00,n10,a.x),mix(n01,n11,a.x),a.y);
    return vec3(height,d*vec2(mix(n10-n00,n11-n01,a.y),mix(n01-n00,n11-n10,a.x)));
}

vec2 hnReliefSlope(vec2 p) {
    return hnHeightSlope(p).yz;
}

vec3 hnNaturalNormal(vec3 position,vec3 normal,float footprint,bool sediment) {
    vec3 alignment=abs(normal);
    vec3 u=alignment.x>max(alignment.y,alignment.z) ? vec3(0,0,1) : vec3(1,0,0);
    vec3 v=alignment.y>max(alignment.x,alignment.z) ? vec3(0,0,1) : vec3(0,1,0);
    vec3 p=hnLandPos(position);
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

// Fold a sloping bed of rock through the terrain. An oblique projection
// keeps the mineral bands continuous around a step and across block faces.
vec3 hnStrata(vec3 position,vec3 base,float footprint,bool sediment) {
    vec3 p=hnLandPos(position);
    vec2 bed=vec2(0.73*p.x+0.51*p.z+0.23*p.y,p.y+0.21*p.z-0.16*p.x);
    float field=hnNoise(bed*0.24);
    float layer=hnNoise(vec2(bed.x*0.67,bed.y*1.67+1.35*field));
    float scale=1.0-smoothstep(0.11,0.43,footprint);
    float split=1.0-smoothstep(0.015,0.105+0.23*footprint,abs(layer-0.39));
    vec3 rock=mix(vec3(0.56,0.65,0.72),vec3(1.23,1.13,0.99),smoothstep(0.14,0.86,field));
    rock*=1.0+scale*(0.37*(layer-0.5)-0.26*split);
    return clamp(base*mix(vec3(1.0),rock,sediment ? 0.40 : 1.0),0.0,1.0);
}

// Snow grains in the wind crust have a common broad slope. The smaller
// crystals return narrow flashes only where the half vector aligns.
void hnSnow(vec3 position,vec3 face,float footprint,inout vec3 base,
            out vec3 normal,out vec4 optical) {
    vec3 p=hnLandPos(position);
    vec2 uv=vec2(p.x+0.47*p.z-0.29*p.y,p.z+0.82*p.y-0.34*p.x);
    float drift=hnNoise(uv*vec2(0.47,1.46));
    float fade=1.0-smoothstep(0.033,0.155,footprint);
    vec2 grains=hnReliefSlope(uv*6.72+drift);
    vec2 slope=hnReliefSlope(uv*vec2(0.98,2.62))*0.088+grains*(0.095*fade);
    vec3 relief=vec3(slope.x-0.34*slope.y,0.82*slope.y-0.29*slope.x,slope.y+0.47*slope.x);
    normal=normalize(face-relief+face*dot(relief,face));
    float crystal=fade*smoothstep(0.53,1.0,dot(grains,grains));
    float compact=(1.0-0.8*max(face.y,0.0))*(1.0-drift);
    base*=mix(vec3(1.01,1.01,0.99),vec3(0.68,0.85,0.94),compact);
    optical=vec4(vec3(0.018),mix(0.65,0.305,crystal));
}

// Packed and blue ice are opaque. Approximate the color of light returning
// through dense ice, with a shorter path in frosty caps and pale fractures.
// Use one world projection across adjoining blocks, including exposed edges.
void hnGlacier(vec3 position,vec3 face,float footprint,inout vec3 base,
               out vec3 normal,out vec4 optical,out float transmission) {
    vec3 p=hnLandPos(position);
    vec2 sheet=vec2(p.x+0.63*p.z-0.14*p.y,p.y+0.17*p.x-0.24*p.z);
    float fold=hnNoise(sheet*vec2(0.173,0.253));
    float vein=hnNoise(sheet*vec2(0.61,1.23)+vec2(fold,1.85*fold));
    float branch=hnNoise(vec2(sheet.x*2.81+vein,sheet.y*1.64+fold));
    float width=max(0.035,0.62*footprint);
    float seam=abs(vein-0.51+0.085*(branch-0.5));
    float join=1.0-smoothstep(0.0,width*1.6,abs(branch-0.49));
    float fracture=max(1.0-smoothstep(0.0,width,seam),0.62*join*(1.0-smoothstep(0.04,0.25,seam)))
                  *min(1.0,0.035/width)*(1.0-smoothstep(0.15,0.65,footprint));
    // The lighter parts of the block texture retain more trapped air.
    float pale=smoothstep(0.14,0.71,hnLuma(base));
    float frost=clamp(0.64*max(0.0,face.y)+0.44*smoothstep(0.23,0.86,fold)
                      +0.66*fracture+0.15*pale-0.17,0.0,1.0);
    float path=(1.0-frost)*(1.42-0.65*vein+0.30*(branch-0.5));
    vec3 body=base*exp(-vec3(2.15,0.64,0.38)*path);
    body.g+=0.20*base.b*path;
    vec3 rim=mix(base,vec3(hnLuma(base)),0.77)*1.54;
    base=clamp(mix(body,rim,frost),0.0,1.0);
    vec2 relief=hnReliefSlope(sheet*2.7);
    vec3 slope=vec3(relief.x+0.17*relief.y,relief.y-0.14*relief.x,0.63*relief.x-0.24*relief.y);
    float strength=(0.038+0.058*fracture)*(1.0-smoothstep(0.05,0.29,footprint));
    normal=normalize(face-strength*(slope-face*dot(face,slope)));
    optical=vec4(vec3(0.019),mix(0.16,0.52,frost));
    transmission=(1.0-frost)*0.46;
}
