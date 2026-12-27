#ifndef HN_FLARE_GLSL
#define HN_FLARE_GLSL

#if HN_FILM == 1 && HN_LENS_STYLE > 0 && HN_DIAGNOSTIC == 0 && defined HN_OVERWORLD
// Sample the solar image in the actual HDR buffer. Four small footprints
// integrate partial cover. A wider measurement rejects a flat white field.
vec3 hnFlareSample(vec2 uv,float level) {
    if(any(lessThanEqual(uv,vec2(0.0))) || any(greaterThanEqual(uv,vec2(1.0))))
        return vec3(0.0);
    if(textureLod(depthtex0,uv,0.0).r<1.0) return vec3(0.0);
    #ifdef DISTANT_HORIZONS
        if(textureLod(dhDepthTex0,uv,0.0).r<1.0) return vec3(0.0);
    #endif
    return max(textureLod(colortex0,uv,level).rgb,vec3(0.0));
}

float hnDiffractionRay(vec2 p,vec2 axis,float width,float reach) {
    float along=abs(dot(p,axis));
    float across=dot(p,vec2(-axis.y,axis.x));
    float d=across/(width+0.012*along);
    float r=along/reach;
    return exp2(-1.8*d*d)/(1.0+5.0*r*r);
}

// Inter-reflection of the pupil. A small radial displacement of the
// coating response gives the outer edge a different color from the core.
vec3 hnGhostPupil(vec2 p,float radius) {
    #if HN_LENS_STYLE == 1
        p.x*=1.34;
    #endif
    float r=length(p)/radius;
    vec3 rim=vec3(r)-vec3(1.035,1.0,0.976);
    return 0.38*(1.0-smoothstep(0.69,1.14,r))+0.62*exp2(-84.0*rim*rim);
}
#endif

vec3 hnSolarFlare(vec2 uv) {
    #if HN_FILM == 1 && HN_LENS_STYLE > 0 && HN_DIAGNOSTIC == 0 && defined HN_OVERWORLD
        if(HN_GLARE<=0.0 || isEyeInWater!=0 || sunPosition.z>=-0.001) return vec3(0.0);
        float altitude=hnSunWorld().y;
        if(altitude<=0.0) return vec3(0.0);

        // Solve for the NDC ray parallel to the view-space sun. Use the
        // existing inverse projection so asymmetric frusta stay aligned.
        vec3 center=(gbufferProjectionInverse*vec4(0.0,0.0,1.0,1.0)).xyz;
        vec2 slope=sunPosition.xy/sunPosition.z;
        vec2 x=gbufferProjectionInverse[0].xy-slope*gbufferProjectionInverse[0].z;
        vec2 y=gbufferProjectionInverse[1].xy-slope*gbufferProjectionInverse[1].z;
        float det=x.x*y.y-x.y*y.x;
        if(abs(det)<1e-6) return vec3(0.0);
        vec2 rhs=slope*center.z-center.xy;
        vec2 sunUV=0.5+0.5*vec2(rhs.x*y.y-rhs.y*y.x,x.x*rhs.y-x.y*rhs.x)/det;
        vec2 margin=min(sunUV,1.0-sunUV);
        if(min(margin.x,margin.y)<=0.0) return vec3(0.0);

        vec2 size=vec2(textureSize(colortex0,0));
        vec2 aspect=vec2(size.x/size.y,1.0);
        float radius=clamp(0.0215*HN_ORB_SIZE*abs(center.z)*sqrt(1.0+dot(slope,slope))
                           /max(length(y),1e-4),0.004,0.16);
        vec2 stepUV=radius*0.32/aspect;
        float level=max(0.0,log2(max(1.0,0.55*radius*size.y)));
        vec3 disk=0.25*(hnFlareSample(sunUV+stepUV,level)+hnFlareSample(sunUV-stepUV,level)
                       +hnFlareSample(sunUV+vec2(stepUV.x,-stepUV.y),level)
                       +hnFlareSample(sunUV+vec2(-stepUV.x,stepUV.y),level));
        float peak=max(disk.r,max(disk.g,disk.b));
        if(peak<=1.3) return vec3(0.0);
        vec3 field=textureLod(colortex0,sunUV,level+3.4).rgb;
        float light=smoothstep(1.3,5.5,peak)*smoothstep(0.28,2.2,hnLuma(disk-field));
        light*=smoothstep(0.0,0.055,altitude)*smoothstep(0.0,radius,min(margin.x*aspect.x,margin.y));
        if(light<=0.0) return vec3(0.0);

        vec2 p=(uv-0.5)*aspect;
        vec2 source=(sunUV-0.5)*aspect;
        vec2 d=p-source;
        float width=max(0.85/size.y,0.0014);
        float reach=0.24+0.9*radius;
        vec3 tint=disk/peak;
        vec3 rays,ghost;
        #if HN_LENS_STYLE == 1
            float line=hnDiffractionRay(d,vec2(1,0),width,1.8*reach);
            line+=0.21*hnDiffractionRay(d,vec2(1,0),width*4.6,reach);
            line+=0.20*hnDiffractionRay(d,vec2(0,1),width,reach*0.48);
            rays=line*vec3(0.44,0.76,1.08);
            ghost=hnGhostPupil(p+0.53*source,0.043)*vec3(0.038,0.15,0.20)
                 +hnGhostPupil(p+1.14*source,0.018)*vec3(0.23,0.095,0.058);
        #else
            float line=hnDiffractionRay(d,vec2(0,1),width,reach);
            line+=hnDiffractionRay(d,vec2(0.8660254,0.5),width,reach);
            line+=hnDiffractionRay(d,vec2(0.8660254,-0.5),width,reach);
            rays=line*vec3(0.99,0.78,0.56);
            ghost=hnGhostPupil(p+0.65*source,0.075)*vec3(0.12,0.17,0.072)
                 +hnGhostPupil(p+1.29*source,0.031)*vec3(0.29,0.112,0.08)
                 +hnGhostPupil(p-0.38*source,0.024)*vec3(0.073,0.12,0.22);
        #endif
        return HN_GLARE*light*tint*(rays+ghost*smoothstep(0.025,0.21,length(source)));
    #else
        return vec3(0.0);
    #endif
}
#endif
