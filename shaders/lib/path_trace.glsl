// The coarse level stores a view-space interval over 4x4 opaque samples.
// The leaf level is immutable depthtex1. Never read the resolved image.
uniform sampler2D colortex11;

float hnPathDepth(float z) {
    return -(gbufferProjectionInverse[2][2]*(2.0*z-1.0)+gbufferProjectionInverse[3][2])/
        max(1e-7,gbufferProjectionInverse[2][3]*(2.0*z-1.0)+gbufferProjectionInverse[3][3]);
}

vec3 hnPathDirection(vec3 axis,vec2 seed) {
    vec3 tangent=cross(abs(axis.y)<0.5 ? vec3(0,1,0) : vec3(1,0,0),axis);
    float phi=seed.x*6.28318531;
    vec3 around=tangent*cos(phi)+cross(axis,tangent)*sin(phi);
    return mat3(gbufferModelView)*(sqrt(1.0-seed.y)*axis+sqrt(seed.y)*around);
}

// Find a transition into visible geometry, rejecting silhouettes where the
// depth discontinuity is too large to be a hit. Screen exits have zero
// confidence. The existing skylight and flood terms cover missing directions.
float hnPathHit(vec3 start,vec3 dir,vec2 focal,ivec2 size,out ivec2 hit,out vec3 point) {
    float front=0.0;
    float endT=0.075;
    const int steps=HN_TRACE_GI==2 ? 17 : 21;
    for(int i=0;i<steps;++i) {
        vec3 q=start+dir*endT;
        if(q.z>=-0.075) break;
        vec2 uv=0.5-focal*q.xy/q.z;
        if(any(lessThan(uv,vec2(0))) || any(greaterThanEqual(uv,vec2(1)))) break;
        ivec2 p=ivec2(uv*vec2(size));
        ivec2 tile=p/4;
        vec2 limits=vec2(0,1e7);
        if(all(lessThan(tile,textureSize(colortex11,0)))) limits=texelFetch(colortex11,tile,0).rg;
        bool empty=-q.z<limits.x-0.001;
        if(!empty) {
            // A sample past the whole interval can only skip to refinement
            // when the tile is fully opaque. Mixed tiles still need a leaf.
            float leaf=texelFetch(depthtex1,p,0).r;
            empty=leaf>=1.0 || (-q.z<=limits.y+0.001 && -q.z<hnPathDepth(leaf));
        }
        if(empty) {
            front=endT;
            endT=endT*1.26+0.068;
            continue;
        }
        if(front==0.0) break;
        float back=endT;
        hit=p;
        for(int j=0;j<5;++j) {
            float t=(front+back)*0.5;
            vec3 probe=start+dir*t;
            vec2 midUV=0.5-focal*probe.xy/probe.z;
            ivec2 leafAt=clamp(ivec2(midUV*vec2(size)),ivec2(0),size-1);
            float z=texelFetch(depthtex1,leafAt,0).r;
            if(z<1.0 && -probe.z>=hnPathDepth(z)) {
                back=t;
                hit=leafAt;
            } else front=t;
        }
        vec2 center=(vec2(hit)+0.5)/vec2(size);
        point=hnViewPoint(center,texelFetch(depthtex1,hit,0).r);
        float error=length(point-(start+dir*back));
        float width=0.047+0.002*abs(point.z)+(back-front);
        if(error>width*2.0 || back<0.12) break;
        float border=min(min(center.x,center.y),1.0-max(center.x,center.y));
        return smoothstep(0.0,0.038,border)*(1.0-smoothstep(width,width*2.0,error))
            *(1.0-smoothstep(20.0,44.0,back));
    }
    return 0.0;
}

// The two canonical coordinates are the replayable identity of the entire
// random walk. Each diffuse draw has PDF cos(theta)/pi, cancelling the
// Lambertian cosine and 1/pi. No bounce samples a previous lighting frame.
vec3 hnPathRadiance(vec3 start,vec4 material,vec2 seed,out float trust) {
    vec3 throughput=vec3(1.0);
    vec3 total=vec3(0.0);
    trust=0.0;
    vec2 focal=0.5/vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
    ivec2 size=textureSize(depthtex1,0);
    const int bounces=HN_TRACE_GI==2 ? 2 : 4;
    for(int k=0;k<bounces;++k) {
        vec3 axis=hnBlockNormal(material.a);
        vec3 dir=hnPathDirection(axis,seed);
        ivec2 hit;
        vec3 next;
        float w=hnPathHit(start+mat3(gbufferModelView)*axis*0.038,dir,focal,size,hit,next);
        if(w<=0.0) break;
        vec4 donor=texelFetch(colortex5,hit,0);
        if(donor.a<0.01 && dot(donor.rgb,donor.rgb)==0.0) break;
        if(donor.a>=0.08 && dot(dir,mat3(gbufferModelView)*hnBlockNormal(donor.a))>=-0.018) break;
        if(k==0) trust=w;
        vec3 light=max(texelFetch(colortex0,hit,0).rgb,vec3(0));
        vec3 reflectance=min(material.rgb*material.rgb,vec3(0.94));
        #if HN_TRACE_GI == 4
            // Store the incoming bounce directly. Only the first receiver
            // is deferred until full resolution, even for zero albedo.
            if(k==0) reflectance=vec3(1.0);
        #endif
        throughput*=reflectance*(0.52*w);
        total+=throughput*light/(1.0+0.38*hnLuma(light));
        if(donor.a<0.08 || max(max(throughput.r,throughput.g),throughput.b)<0.007) break;
        material=donor;
        start=next;
        seed=vec2(hnHash(seed*293.0+5.0),hnHash(seed.yx*431.0-1.0));
    }
    return total;
}
