// Colortex0 still holds linear HDR. Detect red-hot surfaces before the
// glare pass spreads their light. No material tags survive all draws.
float hnThermalSource(vec3 rgb) {
    float warmth=rgb.r-max(1.32*rgb.g,2.30*rgb.b);
    return smoothstep(0.71,2.15,rgb.r)*smoothstep(0.19,0.90,warmth);
}

float hnThermalDepth(float z) {
    vec2 h=gbufferProjectionInverse[2].zw*(2.0*z-1.0)+gbufferProjectionInverse[3].zw;
    return -h.x/max(1e-6,h.y);
}

vec2 hnHeatEddy(vec3 p,float time) {
    // Advection in world space keeps the plume rising as the eye turns.
    float y=p.y-0.84*time;
    vec2 q=vec2(3.72*p.x+2.86*p.z,1.67*y);
    float curl=hnNoise(q*0.73+vec2(2.4,-1.7));
    float sideways=hnNoise(q+vec2(1.31*curl,-0.53*curl));
    float vertical=hnNoise(vec2(2.1*p.z-3.4*p.x+y*0.67,2.8*y+1.9*curl));
    return vec2(2.0*sideways-1.0,vertical-0.5);
}

// Evaluate every component of the bilinear footprint separately. A near
// fence crossing a far plume must not be mixed into the background.
vec3 hnThermalFetch(vec3 source,vec2 uv,vec2 offset,float distanceToFace,ivec2 size) {
    vec2 pixel=uv*vec2(size)-0.5+offset;
    ivec2 origin=ivec2(floor(pixel));
    vec2 f=fract(pixel);
    vec3 result=source;
    float tolerance=0.028+0.009*distanceToFace;
    for(int j=0;j<2;++j) for(int i=0;i<2;++i) {
        ivec2 at=origin+ivec2(i,j);
        if(any(lessThan(at,ivec2(0))) || any(greaterThanEqual(at,size))) continue;
        float z=texelFetch(depthtex0,at,0).r;
        float delta=abs(hnThermalDepth(z)-distanceToFace);
        if(z>=1.0 || delta>=tolerance) continue;
        vec2 w=mix(1.0-f,f,vec2(i,j));
        vec3 other=texelFetch(colortex0,at,0).rgb;
        float trust=1.0-smoothstep(0.30*tolerance,tolerance,delta);
        result+=(other-source)*(w.x*w.y*trust*(1.0-hnThermalSource(other)));
    }
    return max(result,vec3(0.0));
}

vec3 hnHeatRefraction(vec3 source,vec2 uv,float z) {
    #if HN_THERMAL == 0
        return source;
    #else
        if(z>=1.0 || isEyeInWater!=0) return source;
        float receiver=hnThermalDepth(z);
        if(receiver<0.85) return source;
        vec3 view=(gbufferProjectionInverse*vec4(2.0*uv-1.0,1.0,1.0)).xyz;
        vec3 ray=view/max(1e-6,-view.z);
        vec3 up=transpose(mat3(gbufferModelViewInverse))*vec3(0,1,0);
        vec2 vertical=up.xy+ray.xy*up.z;
        if(dot(vertical,vertical)<0.01) return source;
        vertical*=0.5/vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);

        // For height h above a source at depth d, the source projects
        // h/d times 'vertical' below this pixel. Its rising column meets
        // the eye ray at d - up.z*h. Reject sources behind the receiver.
        ivec2 size=textureSize(colortex0,0);
        float weight=0.0, moment=0.0;
        for(int i=0;i<4;++i) {
            float r=0.011+float(i)*(0.018+0.012*float(i));
            vec2 at=uv-vertical*r;
            if(any(lessThan(at,vec2(0.0))) || any(greaterThan(at,vec2(1.0)))) break;
            #if HN_FILM == 1
                vec3 donor=textureLod(colortex0,at,1.25+0.41*float(i)).rgb;
            #else
                vec3 donor=textureLod(colortex0,at,0.0).rgb;
            #endif
            float hot=hnThermalSource(donor);
            if(hot<=0.0) continue;
            // A coarse colour footprint can straddle a nearer silhouette.
            // Confirm heat and depth at the very same full-resolution texel.
            ivec2 pixel=min(ivec2(at*vec2(size)),size-1);
            vec3 exact=texelFetch(colortex0,pixel,0).rgb;
            hot*=smoothstep(0.16,0.57,exact.r-max(exact.g,exact.b));
            if(hot<=0.0) continue;
            float surface=texelFetch(depthtex0,pixel,0).r;
            if(surface>=1.0) continue;
            float d=hnThermalDepth(surface);
            float height=r*d;
            float column=d-height*up.z;
            float sight=smoothstep(-0.08,0.14,receiver-column);
            float plume=(1.0-smoothstep(0.27,2.45,height))*(1.0-smoothstep(23.0,49.0,d));
            float w=hot*sight*plume*smoothstep(0.7,1.9,d);
            weight+=w;
            moment+=w*column;
        }
        if(weight<0.002) return source;
        vec3 world=cameraPosition+(gbufferModelViewInverse*vec4(ray*(moment/weight),1.0)).xyz;
        float time=mod(frameTimeCounter,60.0);
        vec2 flow=hnHeatEddy(world,time);
        if(time>58.0) flow=mix(flow,hnHeatEddy(world,time-60.0),smoothstep(58.0,60.0,time));
        vec2 axis=normalize(vertical*vec2(size));
        vec2 bend=vec2(axis.y,-axis.x)*flow.x+axis*flow.y;
        float power=(1.0-exp(-0.94*weight))*(1.0-hnThermalSource(source));
        float scale=clamp(float(size.y)/1080.0,0.64,1.6);
        vec2 offset=bend*power*scale*(HN_THERMAL==2 ? 3.1 : 1.8);
        return hnThermalFetch(source,uv,offset,receiver,size);
    #endif
}
