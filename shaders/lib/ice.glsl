// Use the tangent coordinates of each block face. Round the slice separately
// so noise on the normal axis cannot jump when the face lies on a grid line.
vec2 hnIceDetail(vec3 pos,vec3 face,float footprint,out vec2 slope) {
    vec3 q=hnEffectPos(pos);
    vec2 p=abs(face.y)>0.5 ? q.xz : (abs(face.x)>0.5 ? q.zy : q.xy);
    p+=floor(dot(abs(face),q)+0.5)*vec2(0.721,-0.317);
    vec2 warp=vec2(hnNoise(1.32*p),hnNoise(1.97*p+5.7))-0.5;
    slope=warp*(0.074*(1.0-smoothstep(0.07,0.48,footprint)));
    // Crossing, broken seams and isolated inclusions. Broaden each profile
    // before reducing its contrast when the pixel covers several features.
    float width=max(0.012,0.57*footprint);
    vec2 k=p+0.34*warp+0.055*(hnNoise(p*8.2)-0.5);
    vec2 d=abs(fract(mat2(0.89,-0.44,0.57,1.21)*k)-0.5);
    float line=1.0-smoothstep(0.0,width,min(d.x,d.y));
    float seam=line*smoothstep(-0.17,0.24,warp.x-warp.y)*min(1.0,0.027/width);
    vec2 cell=6.1*p;
    float seed=hnHash(floor(cell));
    vec2 offset=fract(cell)-0.22-0.56*fract(seed*vec2(13.1,75.7));
    float grain=1.0-smoothstep(0.0,max(0.158,width*6.1),length(offset));
    float bubbles=grain*smoothstep(0.65,0.94,seed)*min(1.0,0.021/width);
    return vec2(seam,bubbles)*(1.0-smoothstep(0.065,0.21,footprint));
}

vec3 hnIcePoint(ivec2 pixel,ivec2 size,float depth) {
    vec2 ndc=(vec2(pixel)+0.5)*(2.0/vec2(size))-1.0;
    vec4 view=gbufferProjectionInverse*vec4(ndc,depth*2.0-1.0,1.0);
    return view.xyz/max(view.w,0.00001);
}

// Fetch depth and radiance from the very same texel. A linear color sampler
// here would bleed foreground reeds through the pane even after depth tests.
vec4 hnIceSample(vec2 at,ivec2 size,vec3 surface,vec3 normal,float backZ) {
    if(any(lessThan(at,vec2(0.0))) || any(greaterThanEqual(at,vec2(size)))) return vec4(0.0);
    ivec2 pixel=ivec2(at);
    float z=texelFetch(depthtex1,pixel,0).r;
    if(z>=1.0) return vec4(0.0);
    vec3 point=hnIcePoint(pixel,size,z);
    float behind=min(surface.z-point.z,dot(surface-point,normal));
    float weight=smoothstep(0.002,0.045,behind)
                *(1.0-smoothstep(0.16,0.42,abs(point.z-backZ)/max(1.0,-backZ)));
    return vec4(texelFetch(colortex4,pixel,0).rgb,1.0)*weight;
}

vec3 hnIce(vec3 pos,vec3 normal,vec3 texel,vec3 lit,vec2 uv) {
    vec3 eye=-pos*inversesqrt(max(dot(pos,pos),1e-8));
    vec3 face=dot(eye,normal)<0.0 ? -normal : normal;
    vec3 u=abs(face.x)>0.5 ? vec3(0,0,1) : vec3(1,0,0);
    vec3 v=abs(face.y)>0.5 ? vec3(0,0,1) : vec3(0,1,0);
    float footprint=max(length(dFdx(pos)),length(dFdy(pos)));
#if HN_SURFACE_GRID > 0
    footprint=max(footprint,1.0/float(HN_SURFACE_GRID));
#endif
    vec2 slope;
    vec2 detail=hnIceDetail(pos,face,footprint,slope);
    float inclusions=clamp(detail.x+1.15*detail.y,0.0,1.0);
    float frost=clamp(0.61*smoothstep(0.43,0.96,texel.b*texel.g)
                     +0.19+3.6*slope.x+0.84*inclusions,0.0,1.0);
    vec3 n=normalize(face+(u*slope.x+v*slope.y)*smoothstep(0.0,0.13,dot(face,eye)));
    float cosine=clamp(dot(n,eye),0.0,1.0);
    float mediumIOR=isEyeInWater==1 ? 1.333 : 1.0;
    float eta=mediumIOR/1.31;
    vec3 refracted=refract(-eye,n,eta);
    float ct=max(0.0,-dot(n,refracted));
    float f0=(eta-1.0)/(eta+1.0);
    float fresnel=ct<=0.0 ? 1.0 : f0*f0+(1.0-f0*f0)*pow(1.0-min(ct,cosine),5.0);

    ivec2 size=textureSize(depthtex1,0);
    ivec2 pixel=clamp(ivec2(uv*vec2(size)),ivec2(0),size-1);
    vec3 scene=texelFetch(colortex4,pixel,0).rgb;
    float z=texelFetch(depthtex1,pixel,0).r;
    vec3 back=hnIcePoint(pixel,size,z);
    vec3 surface=(gbufferModelView*vec4(pos,1.0)).xyz;
    vec3 nv=mat3(gbufferModelView)*face;
    // The opaque snapshot contains no exit face. Assume one parallel slab
    // capped by the available gap, then continue along the incident direction.
    float slab=z>=1.0 ? 1.0 : clamp(dot(surface-back,nv),0.0,1.0);
    float path=slab/max(0.50,ct);
    if(z<1.0 && path>0.004 && ct>0.0 && surface.z<-0.025) {
        vec3 ray=mat3(gbufferModelView)*refracted;
        vec2 focal=0.5*vec2(size)/vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
        vec2 slip=focal*(ray.xy-ray.z*surface.xy/surface.z)*path/max(0.05,-back.z);
        float limit=0.018*float(size.y);
        vec2 at=vec2(pixel)+0.5+slip*limit*inversesqrt(limit*limit+dot(slip,slip));
        float radius=clamp(focal.y*path*(0.003+0.018*frost)/max(0.05,-back.z),0.52,3.5);
        vec2 a=radius*vec2(0.92,0.38);
        vec4 gather=2.0*hnIceSample(at,size,surface,nv,back.z)
                   +hnIceSample(at+a,size,surface,nv,back.z)
                   +hnIceSample(at-a,size,surface,nv,back.z);
#if HN_REFLECT_STEPS >= 12
        vec2 b=vec2(-a.y,a.x);
        gather+=hnIceSample(at+b,size,surface,nv,back.z)
               +hnIceSample(at-b,size,surface,nv,back.z);
#endif
        scene=mix(scene,gather.rgb/max(0.001,gather.a),smoothstep(0.0,2.0,gather.a));
#if HN_DISPERSION == 1
        if (frost < 0.78) {
            vec3 redRay=mat3(gbufferModelView)*refract(-eye,n,mediumIOR/1.306);
            vec3 blueRay=mat3(gbufferModelView)*refract(-eye,n,mediumIOR/1.317);
            vec2 redShift=(redRay.xy-ray.xy)*focal*path/max(-back.z,0.08);
            vec2 blueShift=(blueRay.xy-ray.xy)*focal*path/max(-back.z,0.08);
            float clarity=(1.0-smoothstep(0.35,0.78,frost))*smoothstep(0.015,0.09,ct);
            vec4 red=hnIceSample(at+clamp(redShift,vec2(-2),vec2(2)),size,surface,nv,back.z);
            vec4 blue=hnIceSample(at+clamp(blueShift,vec2(-2),vec2(2)),size,surface,nv,back.z);
            float redWeight=clarity*smoothstep(0.2,0.85,red.a)*smoothstep(0.15,0.7,length(redShift));
            float blueWeight=clarity*smoothstep(0.2,0.85,blue.a)*smoothstep(0.15,0.7,length(blueShift));
            scene.r=mix(scene.r,red.r/max(red.a,0.001),redWeight);
            scene.b=mix(scene.b,blue.b/max(blue.a,0.001),blueWeight);
        }
#endif
    }

    // Extinction preferentially removes red. Milkier regions redirect local
    // illumination into view. Keep the atlas, lamp response and GGX glint.
    vec3 trans=exp(-(vec3(0.55,0.19,0.11)+0.62*frost)*(0.12+path)-1.04*inclusions);
    vec3 body=mix(lit*vec3(0.87,1.11,1.03),hnLuma(lit)*vec3(1.09,1.31,1.42),0.83*inclusions);
    vec3 reflected=lit;
#ifdef HN_OVERWORLD
    if(fresnel>0.036 && isEyeInWater==0) {
        vec4 hit=hnTrace(colortex4,surface,reflect(-eye,n));
        #if HN_LOCAL_REFLECTIONS == 1
            if(hit.a<0.99) {
                vec4 probe=hnLocalReflection(pos+n*0.045,reflect(-eye,n),0.15+0.5*frost);
                reflected=mix(reflected,probe.rgb,probe.a);
            }
        #endif
        reflected=mix(reflected,hit.rgb,hit.a*smoothstep(0.036,0.13,fresnel)*(1.0-0.72*frost));
    }
#endif
    return mix(mix(body,scene,trans),reflected,fresnel);
}
