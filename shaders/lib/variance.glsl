#include "/lib/history.glsl"

#if HN_TRACE_GI == 4
    #include "/lib/irradiance.glsl"
    uniform sampler2D colortex1;
    // Bilateral upsampling after the indirect-only wavelet passes. The
    // actual receiver for cell i of a 2:1 target is full pixel 2*i+1.
    vec3 hnFilteredPaths(vec2 uv,float z) {
        if(isEyeInWater!=0) return vec3(0);
        ivec2 size=textureSize(depthtex1,0);
        ivec2 grid=textureSize(colortex1,0);
        vec4 mat=texelFetch(colortex5,ivec2(uv*vec2(size)),0);
        if(mat.a<0.08) return vec3(0);
        vec3 point=hnViewPoint(uv,z);
        if(point.z<=-84.0) return vec3(0);
        vec3 normal=mat3(gbufferModelView)*hnBlockNormal(mat.a);
        float axis=floor(mat.a*6.0+0.5);
        vec2 scale=vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
        vec2 pos=uv*vec2(grid)-0.5;
        ivec2 base=ivec2(floor(pos));
        vec3 sum=vec3(0.0);
        float total=0.0;
        for(int j=0;j<=1;++j) for(int i=0;i<=1;++i) {
            ivec2 at=base+ivec2(i,j);
            if(any(lessThan(at,ivec2(0))) || any(greaterThanEqual(at,grid))) continue;
            vec2 dist=abs(uv-hnReceiverUV(at,grid,size))*vec2(grid);
            vec2 w=max(vec2(0.0),1.0-dist);
            float weight=w.x*w.y;
            if(weight<=0.00001) continue;
            vec4 meta=texelFetch(colortex13,at,0);
            if(meta.x<=0.0 || mod(meta.y,8.0)!=axis) continue;
            vec3 donor=hnGridPoint(at,grid,size,meta.x,scale);
            if(!hnSamePlane(point,normal,donor,1.0)) continue;
            sum+=texelFetch(colortex1,at,0).rgb*weight;
            total+=weight;
        }
        return min(mat.rgb*mat.rgb,vec3(0.94))*sum/max(total,0.08);
    }
#else
// Reconstruct just the indirect term. A compact edge-stopping filter runs
// after temporal accumulation. Depth is tested against the receiver plane
// so a grazing surface can retain neighbors with noticeably different z.
vec3 hnFilteredPaths(vec2 uv,float z) {
    if(isEyeInWater!=0) return vec3(0);
    ivec2 fullSize=textureSize(depthtex1,0);
    ivec2 grid=textureSize(colortex12,0);
    vec4 mat=texelFetch(colortex5,ivec2(uv*vec2(fullSize)),0);
    if(mat.a<0.08) return vec3(0);
    vec3 point=hnViewPoint(uv,z);
    if(point.z<=-84.0) return vec3(0);
    float axis=floor(mat.a*6.0+0.5);
    float surface=hnSurfaceKey(mat.rgb);
    vec3 normal=mat3(gbufferModelView)*hnBlockNormal(mat.a);
    vec2 scale=vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
    vec2 samplePos=uv*vec2(grid);
    ivec2 center=ivec2(samplePos);
    vec4 middle=texelFetch(colortex12,center,0);
    vec4 info=texelFetch(colortex13,center,0);
    float mean=hnLuma(middle.rgb);
    float variance=hnHistoryVariance(middle.rgb,info.w);
    bool estimate=mod(info.y,8.0)==axis && info.z==surface && floor(middle.w)>=4.0;
    vec3 sum=vec3(0);
    float total=0.0;
    for(int j=-1;j<=1;++j) for(int i=-1;i<=1;++i) {
        ivec2 at=center+ivec2(i,j);
        if(any(lessThan(at,ivec2(0))) || any(greaterThanEqual(at,grid))) continue;
        vec4 meta=texelFetch(colortex13,at,0);
        if(meta.x<=0.0 || mod(meta.y,8.0)!=axis || meta.z!=surface) continue;
        vec2 address=hnReceiverUV(at,grid,fullSize);
        vec3 donor=vec3((2.0*address-1.0)*scale,-1.0)*meta.x;
        float plane=abs(dot(donor-point,normal));
        if(plane>0.025+0.001*meta.x || abs(donor.z-point.z)>0.24+0.036*meta.x) continue;
        vec4 raw=texelFetch(colortex12,at,0);
        vec2 delta=vec2(at)+0.5-samplePos;
        float w=exp2(-1.2*dot(delta,delta));
        if(estimate) {
            float diff=hnLuma(raw.rgb)-mean;
            float spread=variance+hnHistoryVariance(raw.rgb,meta.w);
            w*=1.0/(1.0+diff*diff/(0.00016+2.5*spread));
        }
        sum+=raw.rgb*w;
        total+=w;
    }
    return sum/max(total,0.1);
}
#endif

vec3 hnPathDebug(vec2 uv) {
    ivec2 at=ivec2(uv*vec2(textureSize(colortex12,0)));
    vec4 raw=texelFetch(colortex12,at,0);
    if(raw.w<1.0) return vec3(0);
    float code=8.0*fract(raw.w);
    #if HN_DIAGNOSTIC == 13
        return vec3(floor(raw.w)/16.0);
    #elif HN_DIAGNOSTIC == 14
        int reason=int(code);
        if(reason==0) return vec3(0.05,0.7,0.18); // reused
        if(reason==1) return vec3(0.8,0.2,0.8);  // cut / FOV change
        if(reason==2) return vec3(0.8,0.75,0.1); // frustum
        if(reason==3) return vec3(0.16,0.3,0.9); // missing / stale
        if(reason==4) return vec3(0.2,0.9,0.9);  // normal
        if(reason==5) return vec3(1.0,0.44,0.1); // surface key
        return vec3(0.96,0.06,0.03);             // depth or plane
    #elif HN_DIAGNOSTIC == 15
        return vec3(fract(code)/0.75);
    #else
        float variance=hnHistoryVariance(raw.rgb,texelFetch(colortex13,at,0).w);
        return vec3(min(1.0,6.0*sqrt(variance)));
    #endif
}
