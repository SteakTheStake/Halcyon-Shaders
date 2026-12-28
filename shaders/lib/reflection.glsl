// View-space Z is negative in front of the camera.
float hnReflectZ(float depth) {
    vec4 hit=gbufferProjectionInverse*vec4(0.0,0.0,depth*2.0-1.0,1.0);
    return hit.z/max(hit.w,0.00001);
}

// A bilinear sample alone can import a bright foreground texel or sky
// into the reflected wall. Filter with the depth of the confirmed hit.
// Missing coverage belongs to the environment, even on a thin silhouette.
vec4 hnReflectFootprint(sampler2D source,vec2 uv,float hitZ,ivec2 size) {
    vec2 p=uv*vec2(size);
    ivec2 a=ivec2(p);
    vec2 offset=p-(vec2(a)+0.5);
    ivec2 d=clamp(a+ivec2(sign(offset)),ivec2(0),size-1);
    ivec2 b=ivec2(d.x,a.y), c=ivec2(a.x,d.y);
    vec2 f=abs(offset);
    vec4 w=vec4(1.0-f.x,f.x,1.0-f.x,f.x)*vec4(1.0-f.y,1.0-f.y,f.y,f.y);
    vec3 depth=vec3(texelFetch(depthtex1,b,0).x,texelFetch(depthtex1,c,0).x,texelFetch(depthtex1,d,0).x);
    vec3 z=vec3(hnReflectZ(depth.x),hnReflectZ(depth.y),hnReflectZ(depth.z));
    float tolerance=0.035-0.006*hitZ;
    w.yzw*=(1.0-step(vec3(1.0),depth))*(1.0-smoothstep(tolerance,2.0*tolerance,abs(z-hitZ)));
    vec3 color=texelFetch(source,a,0).rgb*w.x+texelFetch(source,b,0).rgb*w.y
              +texelFetch(source,c,0).rgb*w.z+texelFetch(source,d,0).rgb*w.w;
    // The central tap is always valid, with at least one quarter weight.
    float coverage=dot(w,vec4(1.0));
    return vec4(color/coverage,coverage);
}

// March only opaque depth. The depth tap must name a single surface,
// independently of the sampler's magnification filter.
vec4 hnTrace(sampler2D source,vec3 surface,vec3 reflected) {
#if HN_REFLECT_STEPS > 0
    vec3 v=mat3(gbufferModelView)*reflected;
    vec2 focal=0.5/vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
    ivec2 size=textureSize(depthtex1,0);
    float prev=0.0;
    for (int i=0;i<HN_REFLECT_STEPS;++i) {
        float u=(float(i)+1.0)/float(HN_REFLECT_STEPS);
        float travel=0.08+u*u*(2.0+u*45.0);
        if(travel<=0.12) continue;
        vec3 candidate=surface+v*travel;
        if(candidate.z>-0.12) break;
        vec2 at=0.5-focal*candidate.xy/candidate.z;
        float edge=max(abs(at.x-0.5),abs(at.y-0.5));
        if(edge>=0.495) break;
        float depth=texelFetch(depthtex1,ivec2(at*vec2(size)),0).r;
        float hitZ=hnReflectZ(depth);
        float delta=hitZ-candidate.z;
        if(depth<1.0 && delta>=0.0 && delta<travel-prev+0.21) {
            // Retain the last confirmed hit even if the final midpoint misses.
            vec2 hitUV=at;
            float lo=prev, hi=travel;
            for(int j=0;j<4;++j) {
                float mid=0.5*(lo+hi);
                vec3 test=surface+v*mid;
                at=0.5-focal*test.xy/test.z;
                float z=texelFetch(depthtex1,ivec2(at*vec2(size)),0).r;
                float midZ=hnReflectZ(z);
                if(z<1.0 && midZ>=test.z) {
                    hi=mid;
                    hitUV=at;
                    hitZ=midZ;
                } else lo=mid;
            }
            // A ledge entering the screen ray can be in front of the
            // whole final interval. Count only the unexplained distance
            // outside its Z range, so coarser presets keep planar hits.
            float gap=hitZ-(surface.z+max(v.z*lo,v.z*hi));
            float tolerance=0.035-0.003*hitZ;
            float trust=1.0-smoothstep(tolerance,3.0*tolerance,gap);
            edge=max(abs(hitUV.x-0.5),abs(hitUV.y-0.5));
            trust*=1.0-smoothstep(0.38,0.495,edge);
            trust*=smoothstep(0.12,0.5,hi)*(1.0-smoothstep(32.0,47.0,hi));
            if(trust<=0.0) break;
            vec4 result=hnReflectFootprint(source,hitUV,hitZ,size);
            return vec4(result.rgb,result.a*trust);
        }
        prev=travel;
    }
#endif
    // Zero confidence leaves each material's own environment intact,
    // including the submerged side of the water and sheltered puddles.
    return vec4(0.0);
}
