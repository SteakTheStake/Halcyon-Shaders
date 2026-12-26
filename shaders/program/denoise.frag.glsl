#include "/lib/settings.glsl"
#include "/lib/history.glsl"
#include "/lib/face_normal.glsl"
#include "/lib/irradiance.glsl"

uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelView;
uniform sampler2D colortex5;
#ifndef RGBA16F
    const int RGBA16F=34842;
#endif
const int colortex1Format=RGBA16F;

#ifdef HN_DENOISE_1
    const int spacing=1;
#else
    uniform sampler2D colortex1;
    #ifdef HN_DENOISE_2
        const int spacing=2;
    #else
        const int spacing=4;
    #endif
#endif

vec4 hnReadReturn(ivec2 tap,vec4 meta) {
    #ifdef HN_DENOISE_1
        return vec4(texelFetch(colortex12,tap,0).rgb,max(0.0,meta.w));
    #else
        return texelFetch(colortex1,tap,0);
    #endif
}

// Three half-resolution a trous iterations. Only this workspace flips.
// Keep raw history, variance metadata and replay samples untouched.
/* RENDERTARGETS: 1 */
void main() {
    ivec2 center=ivec2(gl_FragCoord.xy);
    vec4 info=texelFetch(colortex13,center,0);
    if(info.x<=0.0) {
        gl_FragData[0]=vec4(0.0);
        return;
    }
    ivec2 grid=textureSize(colortex13,0), fullSize=textureSize(colortex5,0);
    vec2 scale=vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
    float axis=mod(info.y,8.0);
    vec3 normal=mat3(gbufferModelView)*hnBlockNormal(axis/6.0);
    vec3 point=hnGridPoint(center,grid,fullSize,info.x,scale);
    vec4 prior=hnReadReturn(center,info);
    vec3 sum=prior.rgb;
    float second=prior.a;
    float total=1.0;
    for(int j=-1;j<=1;++j) for(int i=-1;i<=1;++i) {
        if(i==0 && j==0) continue;
        ivec2 at=center+ivec2(i,j)*spacing;
        if(any(lessThan(at,ivec2(0))) || any(greaterThanEqual(at,grid))) continue;
        vec4 meta=texelFetch(colortex13,at,0);
        if(meta.x<=0.0 || mod(meta.y,8.0)!=axis) continue;
        vec3 donor=hnGridPoint(at,grid,fullSize,meta.x,scale);
        if(!hnSamePlane(point,normal,donor,float(spacing))) continue;
        vec4 sampleLight=hnReadReturn(at,meta);
        float w=(i==0 || j==0) ? 0.5 : 0.25;
        #ifndef HN_DENOISE_1
            // Compare only after pooling the first neighbors. A single hot
            // path is not evidence of a lighting boundary. Variance sets
            // the tolerance at wider spacings, including the first frame.
            vec3 d=prior.rgb-sampleLight.rgb;
            float delta=dot(d,vec3(0.2126,0.7152,0.0722));
            float range=0.0009+16.0*(prior.a+sampleLight.a);
            w*=range/(range+delta*delta);
        #endif
        sum+=sampleLight.rgb*w;
        second+=sampleLight.a*w*w;
        total+=w;
    }
    gl_FragData[0]=vec4(sum/total,second/(total*total));
}
