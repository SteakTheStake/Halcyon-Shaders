#include "/lib/settings.glsl"
#include "/lib/environment.glsl"

uniform sampler2D colortex0;
uniform sampler2D depthtex1;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform vec3 previousCameraPosition;
uniform int frameCounter;

#include "/lib/indirect.glsl"
#include "/lib/history.glsl"
#include "/lib/path_trace.glsl"

#ifndef RGBA16F
const int RGBA16F=34842;
#endif
const int colortex12Format=RGBA16F;
const int colortex13Format=RGBA16F;
const bool colortex12Clear=false;
const bool colortex13Clear=false;
#if HN_TRACE_GI == 4
    #include "/lib/path_reuse.glsl"
    const int colortex14Format=RGBA16F;
    const bool colortex14Clear=false;
    /* RENDERTARGETS: 12,13,14 */
#else
    /* RENDERTARGETS: 12,13 */
#endif

// Reasons correspond to the rejection view. A previous texel must belong to
// this surface *and* the preceding frame. This also rejects stale buffers.
int hnCheckPrevious(ivec2 at,vec3 expected,vec4 material,out vec4 meta) {
    ivec2 grid=textureSize(colortex13,0);
    if(any(lessThan(at,ivec2(0))) || any(greaterThanEqual(at,grid))) return 2;
    meta=texelFetch(colortex13,at,0);
    if(any(isnan(meta)) || any(isinf(meta)) || meta.x<=0.0 ||
       floor(meta.y/8.0)!=float((frameCounter-1)%128)) return 3;
    if(meta.y!=hnHistoryStamp(material.a,frameCounter-1)) return 4;
    if(meta.z!=hnSurfaceKey(material.rgb)) return 5;
    vec2 uv=hnReceiverUV(at,grid,textureSize(depthtex1,0));
    vec2 focal=vec2(gbufferPreviousProjection[0][0],gbufferPreviousProjection[1][1]);
    vec3 previous=vec3((2.0*uv-1.0)/focal,-1)*meta.x;
    vec3 axis=mat3(gbufferPreviousModelView)*hnBlockNormal(material.a);
    if(abs(dot(previous-expected,axis))>0.026+0.0011*meta.x ||
       abs(previous.z-expected.z)>0.22+0.027*meta.x) return 6;
    return 0;
}

int hnReproject(vec3 point,vec4 material,out vec3 expected,out ivec2 at,out vec4 old,out float second) {
    vec3 shift=cameraPosition-previousCameraPosition;
    vec2 change=vec2(gbufferPreviousProjection[0][0]*gbufferProjectionInverse[0][0],
                     gbufferPreviousProjection[1][1]*gbufferProjectionInverse[1][1]);
    if(frameCounter<2 || dot(shift,shift)>36.0 || any(greaterThan(abs(change-1.0),vec2(0.018)))) return 1;
    vec3 local=(gbufferModelViewInverse*vec4(point,1.0)).xyz;
    expected=(gbufferPreviousModelView*vec4(local+shift,1.0)).xyz;
    vec4 clip=gbufferPreviousProjection*vec4(expected,1.0);
    if(clip.w<0.05 || abs(clip.z)>clip.w) return 2;
    vec2 uv=0.5+0.5*clip.xy/clip.w;
    if(any(lessThan(uv,vec2(0))) || any(greaterThanEqual(uv,vec2(1)))) return 2;
    at=ivec2(uv*vec2(textureSize(colortex13,0)));
    vec4 meta;
    int reason=hnCheckPrevious(at,expected,material,meta);
    if(reason!=0) return reason;
    second=meta.w;
    old=texelFetch(colortex12,at,0);
    if(any(isnan(old)) || any(isinf(old)) || old.w<1.0 || old.w>=17.0) return 3;
    return 0;
}

void main() {
    gl_FragData[0]=vec4(0);
    gl_FragData[1]=vec4(0);
    #if HN_TRACE_GI == 4
        gl_FragData[2]=vec4(0);
    #endif
    ivec2 size=textureSize(depthtex1,0);
    vec2 uv=hnReceiverUV(ivec2(gl_FragCoord.xy),textureSize(colortex13,0),size);
    ivec2 p=ivec2(uv*vec2(size));
    float z=texelFetch(depthtex1,p,0).r;
    vec4 material=texelFetch(colortex5,p,0);
    if(isEyeInWater!=0 || z>=1.0 || material.a<0.08) return;
    vec3 point=hnViewPoint(uv,z);
    float reach=1.0-smoothstep(46.0,84.0,-point.z);
    if(reach<=0.0) return;

    ivec2 at;
    vec3 expected;
    vec4 old;
    float previousMoment;
    int reason=hnReproject(point,material,expected,at,old,previousMoment);
    vec2 scramble=vec2(hnHash(gl_FragCoord.xy),hnHash(gl_FragCoord.yx+43.8));
    vec2 seed=fract(scramble+vec2(0.75487767,0.56984029)*float(frameCounter%4096));
    vec3 color;
    float confidence;
    #if HN_TRACE_GI == 4
        vec4 stream=vec4(0.0), estimate=vec4(0.0);
        float target=1.0;
        // Round the canonical seed once, so every subsequent replay starts at
        // precisely the same point even after storage in a half-float image.
        seed=floor(seed*2048.0)/2048.0;
        hnMergePath(point,material,vec4(seed,1,1),0.0,stream,estimate,target);
        if(reason==0) {
            vec2 key=gl_FragCoord.xy+vec2(0.73,0.26)*float(frameCounter%1024);
            vec4 temporal=texelFetch(colortex14,at,0);
            if(hnValidStream(temporal))
                hnMergePath(point,material,temporal,hnHash(key+31.0),stream,estimate,target);
            float turn=hnHash(key);
            ivec2 offset=turn<0.5 ? ivec2(1,0) : ivec2(0,1);
            ivec2 neighbor=at+(fract(turn*2.0)<0.5 ? offset : -offset);
            vec4 meta;
            if(hnCheckPrevious(neighbor,expected,material,meta)==0) {
                vec4 spatial=texelFetch(colortex14,neighbor,0);
                // A neighboring walk can see an entirely different emitter.
                // Discount its proposal count before merging correlations.
                if(hnValidStream(spatial)) {
                    spatial.w=min(spatial.w,1.0);
                    hnMergePath(point,material,spatial,hnHash(key-17.0),stream,estimate,target);
                }
            }
        }
        stream.z/=stream.w*target;
        color=estimate.rgb/stream.w;
        confidence=estimate.w/stream.w;
        gl_FragData[2]=stream;
    #else
        color=hnPathRadiance(point,material,seed,confidence);
    #endif
    color=clamp(color*reach,0.0,6.0);
    float y=hnLuma(color);
    float moment=y*y;
    float age=1.0;
    if(reason==0) {
        age=min(floor(old.w)+1.0,16.0);
        #if HN_TRACE_GI != 4
            color=mix(old.rgb,color,1.0/age);
        #else
            // An estimate of per-frame variance from adjacent differences.
            float change=y-hnLuma(old.rgb);
            moment=0.5*change*change;
        #endif
        // Replay mode reuses proposals, never prior RGB. Removed lights
        // cannot remain in the image through a second temporal integrator.
        moment=mix(previousMoment,moment,1.0/age);
    }
    // 1/8 per reason, at most 3/32 within the reason for hit confidence.
    float packedAge=age+0.125*float(reason)+0.09375*confidence;
    gl_FragData[0]=vec4(color,packedAge);
    gl_FragData[1]=vec4(-point.z,hnHistoryStamp(material.a,frameCounter),hnSurfaceKey(material.rgb),moment);
}
