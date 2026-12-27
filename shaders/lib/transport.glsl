// A single local diffuse bounce from the frozen opaque pass. Sparse cosine
// samples trace a bounded volume in screen space and use no frame history.
vec2 hnTransportUV(vec3 point,vec2 focal) {
    return 0.5-focal*point.xy/point.z;
}

bool hnTransportValidUV(vec2 uv) {
    return all(greaterThanEqual(uv,vec2(0.0))) && all(lessThan(uv,vec2(1.0)));
}

vec3 hnTransportRay(sampler2D opaque,vec3 start,vec3 direction,vec2 focal,ivec2 size) {
    const int stepCount=HN_REFLECT_STEPS>=12 ? 10 : 7;
    float lastT=0.0;
    bool lastInFront=false;
    for(int i=0;i<stepCount;++i) {
        float u=(float(i)+1.0)/float(stepCount);
        float t=0.08+u*(1.3+5.1*u);
        vec3 samplePoint=start+direction*t;
        if(samplePoint.z>=-0.10) break;
        vec2 at=hnTransportUV(samplePoint,focal);
        if(!hnTransportValidUV(at)) break;
        float depth=texelFetch(depthtex1,ivec2(at*vec2(size)),0).r;
        float behind=hnReflectZ(depth)-samplePoint.z;
        if(depth>=1.0 || behind<0.0) {
            lastInFront=true;
            lastT=t;
            continue;
        }
        // At a silhouette, the first depth behind the ray can belong to a
        // disconnected foreground layer. Refine and verify in view space.
        if(!lastInFront) {
            lastT=t;
            continue;
        }
        float lo=lastT;
        float hi=t;
        vec2 hitUV=at;
        float hitDepth=depth;
        for(int j=0;j<3;++j) {
            float mid=0.5*(lo+hi);
            vec3 probe=start+direction*mid;
            vec2 midUV=hnTransportUV(probe,focal);
            if(!hnTransportValidUV(midUV)) break;
            float midDepth=texelFetch(depthtex1,ivec2(midUV*vec2(size)),0).r;
            if(midDepth<1.0 && hnReflectZ(midDepth)>=probe.z) {
                hi=mid;
                hitUV=midUV;
                hitDepth=midDepth;
            } else lo=mid;
        }
        ivec2 hitPixel=ivec2(hitUV*vec2(size));
        vec2 center=(vec2(hitPixel)+0.5)/vec2(size);
        vec3 donor=hnViewPoint(center,hitDepth);
        vec3 offset=donor-start;
        float along=dot(offset,direction);
        float error=length(offset-direction*along);
        float thickness=0.08+0.004*abs(donor.z)+0.2*(hi-lo);
        if(along<max(0.16,lo-thickness) || along>hi+thickness || error>2.0*thickness) break;
        vec4 material=texelFetch(colortex5,hitPixel,0);
        if(!hnDiffuseDonor(material)) break;
        if(material.a>=0.08) {
            vec3 n=mat3(gbufferModelView)*hnBlockNormal(material.a);
            if(dot(n,-direction)<0.025) break;
        }
        float border=min(min(hitUV.x,hitUV.y),1.0-max(hitUV.x,hitUV.y));
        float trust=smoothstep(0.0,0.045,border)*(1.0-smoothstep(thickness,2.0*thickness,error));
        // Compress isolated bright donors and fade the finite trace radius.
        vec3 incoming=hnDiffuseFlux(texelFetch(opaque,hitPixel,0).rgb);
        return incoming*(trust*(1.0-smoothstep(4.0,6.5,along)));
    }
    return vec3(0.0);
}

vec3 hnTransport(sampler2D opaque,vec2 uv,float depth) {
    if(depth>=1.0 || isEyeInWater!=0) return vec3(0.0);
    ivec2 size=textureSize(depthtex1,0);
    ivec2 pixel=clamp(ivec2(uv*vec2(size)),ivec2(0),size-1);
    vec4 material=texelFetch(colortex5,pixel,0);
    if(material.a<0.08) return vec3(0.0);
    vec3 origin=hnViewPoint(uv,depth);
    float fade=1.0-smoothstep(22.0,40.0,-origin.z);
    if(fade<=0.0) return vec3(0.0);
    vec3 worldNormal=hnBlockNormal(material.a);
    mat3 view=mat3(gbufferModelView);
    vec3 normal=view*worldNormal;
    vec3 x=view*normalize(cross(abs(worldNormal.y)<0.5 ? vec3(0,1,0) : vec3(1,0,0),worldNormal));
    vec3 y=cross(normal,x);
    vec3 world=(gbufferModelViewInverse*vec4(origin,1.0)).xyz+cameraPosition;
    vec3 cell=floor(world+worldNormal*0.018);
    float angle=6.2831853*hnHash(cell.xz+cell.y*vec2(0.37,0.71));
    vec2 around=vec2(cos(angle),sin(angle));
    const int rayCount=HN_REFLECT_STEPS>=16 ? 4 : 3;
    const mat2 turn=mat2(-0.73737,0.67549,-0.67549,-0.73737);
    vec2 focal=0.5/vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
    vec3 total=vec3(0.0);
    for(int i=0;i<rayCount;++i) {
        float r2=(float(i)+0.5)/float(rayCount);
        vec3 ray=normal*sqrt(1.0-r2)+sqrt(r2)*(x*around.x+y*around.y);
        total+=hnTransportRay(opaque,origin+normal*0.055,ray,focal,size);
        around=turn*around;
    }
    // The sky and block-light terms already supply low-frequency fill.
    // Trace the same fraction of the incident field as the multi-hit modes.
    return total*min(material.rgb*material.rgb,vec3(0.94))*(fade*0.52/float(rayCount));
}
