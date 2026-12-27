// Fine relief is continuous across tile boundaries. Project the grain onto
// the two axes of the original face before perturbing its normal.
vec3 hnWearAxis(vec3 face) {
    return abs(face.x)>0.5 ? vec3(0,0,1) : vec3(1,0,0);
}
void hnWeatherSurface(int id,vec3 relative,vec3 face,float pixel,float sky,float contact,
                      inout vec3 albedo,inout vec3 n) {
    if(pixel>0.64) return;
    vec3 p=cameraPosition+relative;
    vec3 u=hnWearAxis(face),v=abs(face.y)>0.5 ? vec3(0,0,1) : vec3(0,1,0);
    vec2 uv=vec2(dot(p,u),dot(p,v));
    float fine=1.0-smoothstep(0.015,0.095,pixel);
    float shape=1.0-smoothstep(0.13,0.64,pixel);
    float top=max(face.y,0.0);
    float dry=0.0,humid=0.0;
#if HN_BIOME_AIR == 1
    dry=hnDustAir;
    humid=clamp(hnMarshAir+0.81*hnPineAir,0.0,1.0);
#endif
    vec2 projected=p.xz+vec2(0.39,-0.68)*p.y;
    float region=hnNoise(projected*0.108);
    float stain=hnNoise(projected*0.61+region*1.7);
    vec2 relief=vec2(0.0);
    vec3 tint=vec3(1.0);
    if(hnTimberBlock(id) || id==128) {
        bool horizontal=id==128 || abs(dot(hnTrunkAxis(id),u))>0.5;
        vec2 grain=horizontal ? uv.yx : uv;
        float whorl=hnNoise(grain*vec2(1.8,0.81)+region);
        vec2 cut=grain*vec2(12.4,1.58)+vec2(1.53*whorl+0.46*stain,0.0);
        relief=hnReliefSlope(cut)*vec2(0.154,0.044);
        if(horizontal) relief=relief.yx;
        if(id==128) relief*=0.54;
        float fiber=hnNoise(cut);
        float bleach=sky*sky*(0.28+0.62*region)*smoothstep(0.28,0.94,stain);
        tint*=mix(vec3(0.69,0.59,0.50),vec3(1.18,1.15,1.14),mix(0.64,fiber,fine));
        tint=mix(tint,vec3(1.13,1.21,1.29),bleach*0.44);
    } else if(hnMetal(id)) {
        relief=hnReliefSlope(uv*vec2(0.75,20.0))*vec2(0.004,0.031);
        float copper=smoothstep(0.12,0.46,albedo.r-albedo.g)*(1.0-smoothstep(0.50,0.83,albedo.g));
        float oxide=(id==134 ? copper : 0.0)*smoothstep(0.57,0.79,stain+0.22*(region-0.5))*shape;
        albedo=mix(albedo,vec3(0.067,0.34,0.24),0.48*oxide);
    } else {
        // Broad deposits weather independently of the strata beneath them.
        float seep=smoothstep(0.29,0.81,stain)*(1.0-top)*sky;
        tint*=mix(vec3(0.84,0.90,1.0),vec3(1.12,1.065,0.93),region);
        tint*=1.0-0.24*seep;
        if(id==110 && humid>0.02) {
            float rough=hnNoise(uv*5.3+region);
            float growth=humid*smoothstep(0.12,0.68,sky)*(1.0-0.48*sky*sky)
                        *smoothstep(0.56,0.74,0.51*stain+0.28*region+0.21*rough+0.13*top);
            albedo=mix(albedo,vec3(0.10,0.164,0.046)*(0.62+rough),growth*shape);
        }
        if(id==129) relief=hnReliefSlope(uv*vec2(2.9,8.3))*0.069;
    }
    float dust=top*smoothstep(0.2,0.86,stain)*(0.095+0.32*dry+0.14*(1.0-sky))
              *(1.0-rainStrength*sky);
    // A tile boundary through continuous grain is not an exposed edge.
    // Keep the stain and fibre variation across the join without a bright rim.
    float polish=0.0;
    if(!hnContinuousFace(id,face)) {
        vec2 boundary=abs(fract(uv)-0.5);
        polish=smoothstep(0.467,0.499,max(boundary.x,boundary.y))*fine
              *smoothstep(0.48,0.8,stain)*contact;
    }
    albedo=mix(albedo*tint,vec3(0.43,0.323,0.20),dust)*shape+albedo*(1.0-shape);
    albedo=clamp(albedo*(1.0+0.23*polish),0.0,1.0);
    vec3 slope=u*relief.x+v*relief.y;
    n=normalize(n-(slope-face*dot(face,slope))*fine);
}

// Tangent-aligned microfacet glints remain in the direct-light channel.
vec3 hnGrainLight(int id,vec3 relative,vec3 n,vec3 face,vec3 base,vec3 l,float pixel) {
    vec3 view=-relative*inversesqrt(max(dot(relative,relative),1e-6));
    vec3 h=view+l;
    h*=inversesqrt(max(1e-6,dot(h,h)));
    float gate=max(0.0,dot(l,n))*(1.0-smoothstep(0.032,0.14,pixel));
    if(gate<=0.0) return vec3(0.0);
    if(hnTimberBlock(id) || id==128 || hnMetal(id)) {
        vec3 axis=hnTrunkAxis(id);
        vec3 t=hnTimberBlock(id) && abs(dot(axis,face))<0.5 ? axis : hnWearAxis(face);
        vec2 a=vec2(dot(t,h),dot(cross(face,t),h));
        float shine=exp2(-dot(a*a,vec2(76.0,9.0)))*max(dot(n,h),0.0);
        return (hnMetal(id) ? base*0.33 : vec3(0.047,0.036,0.024))*shine*gate;
    }
#if HN_PATINA == 2
    vec3 p=relative+cameraPosition;
    vec2 q=(p.xz+p.y*vec2(0.92,-0.43))*18.0;
    vec2 cell=floor(q);
    vec2 jitter=vec2(hnHash(cell),hnHash(cell+7.51))-0.5;
    vec2 d=fract(q)-0.5-jitter*0.59;
    float area=1.0+6800.0*pixel*pixel;
    float spark=exp2(-94.0*dot(d,d)/area)/area;
    vec3 flake=normalize(n+vec3(jitter.x,jitter.y,0.34*jitter.x-0.53*jitter.y)*1.25);
    float spec=pow(clamp(dot(flake,h),0.0,1.0),152.0);
    return vec3(1.0,0.94,0.83)*(spark*spec*gate*(id==114 ? 3.8 : 1.75));
#else
    return vec3(0.0);
#endif
}
