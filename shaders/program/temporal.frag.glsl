#include "/lib/settings.glsl"
uniform sampler2D colortex0;
uniform sampler2D colortex15;
uniform sampler2D depthtex0;
uniform mat4 gbufferProjection, gbufferProjectionInverse, gbufferPreviousProjection;
uniform mat4 gbufferModelView, gbufferModelViewInverse, gbufferPreviousModelView;
uniform vec3 cameraPosition, previousCameraPosition;
uniform float frameTime;
uniform int frameCounter;
in vec2 texcoord;

#if HN_SHUTTER > 0
    // A 16-bit clock can stall during long exposures at high refresh rates.
    #ifndef RGBA32F
    const int RGBA32F=34836;
    #endif
    const int colortex15Format=RGBA32F;
#else
    #ifndef RGBA16F
    const int RGBA16F=34842;
    #endif
    const int colortex15Format=RGBA16F;
#endif
const bool colortex15Clear=false;

#if HN_SHUTTER > 0 && HN_FILM == 1 && HN_TRAILS == 1
// Average the cubic luminance of highlights while retaining their hue.
// Below a low gray threshold the shutter remains linear. Accumulate in
// this space to avoid repeatedly rounding a decoded running exposure.
float hnTrailScale(vec3 c) {
    return max(1.0,dot(c,vec3(0.2126,0.7152,0.0722))/0.055);
}
#endif

float hnDelta(mat4 a,mat4 b) {
    mat4 d=a-b;
    vec4 v=max(max(abs(d[0]),abs(d[1])),max(abs(d[2]),abs(d[3])));
    return max(max(v.x,v.y),max(v.z,v.w));
}
bool hnValidSample(vec4 s) {
    return !any(isnan(s)) && !any(isinf(s)) && s.a>0.0;
}

// Use the nearest depth-compatible history taps only. Renormalizing the
// weights prevents a rejected foreground tap from darkening a background.
vec4 hnHistory(vec2 uv, float distanceZ, ivec2 size) {
    vec2 p=uv*vec2(size)-0.5;
    ivec2 base=ivec2(floor(p));
    vec2 f=fract(p);
    vec4 sum=vec4(0.0);
    for(int i=0;i<4;++i) {
        ivec2 offset=ivec2(i%2,i/2);
        ivec2 q=clamp(base+offset,ivec2(0),size-1);
        vec4 h=texelFetch(colortex15,q,0);
        vec2 w=mix(1.0-f,f,vec2(offset));
        if(hnValidSample(h) && abs(h.a-distanceZ)<max(0.012,distanceZ*0.008))
            sum+=vec4(h.rgb,1.0)*(w.x*w.y);
    }
    return vec4(sum.rgb/max(sum.a,0.0001),sum.a);
}

/* RENDERTARGETS: 0,15 */
void main() {
    ivec2 pixel=ivec2(gl_FragCoord.xy);
    vec3 current=texelFetch(colortex0,pixel,0).rgb;
    vec3 result=current;
    float tag=0.0;
    float weight=0.0;
    vec2 motion=vec2(0.0);
    vec3 travel=cameraPosition-previousCameraPosition;
    bool reset=frameCounter<2 || hnDelta(gbufferProjection,gbufferPreviousProjection)>0.00005;
    // Motion is useful even when the shutter owns the history buffer.
    #if HN_DIAGNOSTIC == 17 || (HN_TEMPORAL_AA == 1 && HN_SHUTTER == 0)
        ivec2 size=textureSize(colortex0,0);
        float z=texelFetch(depthtex0,pixel,0).r;
        vec4 v=gbufferProjectionInverse*vec4(texcoord*2.0-1.0,2.0*z-1.0,1.0);
        vec3 view=v.xyz/max(v.w,1e-7);
        // Sky responds to camera rotation only.
        float finitePoint=z<1.0 ? 1.0 : 0.0;
        vec3 world=(gbufferModelViewInverse*vec4(view,finitePoint)).xyz;
        vec4 prev=gbufferPreviousModelView*vec4(world+travel*finitePoint,finitePoint);
        vec4 clip=gbufferPreviousProjection*prev;
        vec2 uv=0.5+0.5*clip.xy/max(clip.w,1e-6);
        if(clip.w>0.0 && frameCounter>=2) motion=(texcoord-uv)*vec2(size);
    #endif
    #if HN_SHUTTER > 0
        vec4 old=texelFetch(colortex15,pixel,0);
        #if HN_FILM == 1 && HN_TRAILS == 1
            float boost=hnTrailScale(current);
            current*=boost*boost;
            result=current;
        #endif
        float seconds=float(HN_SHUTTER);
        reset=reset || dot(travel,travel)>1e-9 || hnDelta(gbufferModelView,gbufferPreviousModelView)>0.00005;
        if(!reset && hnValidSample(old) && old.a<=seconds) {
            float dt=min(max(0.0,frameTime),seconds-old.a);
            tag=min(seconds,old.a+dt);
            float fraction=dt/max(0.000001,tag);
            weight=1.0-fraction;
            result=mix(old.rgb,current,fraction);
        } else {
            tag=min(seconds,max(0.000001,frameTime));
        }
    #elif HN_TEMPORAL_AA == 1
        // Sky, hands and extreme lens changes keep the current sample.
        tag=(z<1.0 && -view.z>0.55) ? -view.z : 0.0;
        if(!reset && tag>0.0 && clip.w>0.0 && dot(travel,travel)<9.0 &&
           all(greaterThan(uv,vec2(0.0))) && all(lessThan(uv,vec2(1.0)))) {
            vec4 history=hnHistory(uv,-prev.z,size);
            vec3 lo=current,hi=current;
            for(int i=0;i<4;++i) {
                int s=(i%2)*2-1;
                ivec2 q=pixel+(i<2 ? ivec2(s,0) : ivec2(0,s));
                vec3 c=texelFetch(colortex0,clamp(q,ivec2(0),size-1),0).rgb;
                lo=min(lo,c);
                hi=max(hi,c);
            }
            vec3 prior=clamp(history.rgb,lo,hi);
            vec3 change=abs(current-prior)/(0.025+max(current,prior));
            float reactive=max(change.x,max(change.y,change.z));
            weight=history.a*mix(0.81,0.12,smoothstep(0.18,0.72,reactive));
            weight*=1.0-0.7*smoothstep(6.0,48.0,length(motion));
            result=mix(current,prior,weight);
        }
    #endif
    gl_FragData[1]=vec4(result,tag);
    #if HN_SHUTTER > 0 && HN_FILM == 1 && HN_TRAILS == 1
        result*=pow(hnTrailScale(result),-2.0/3.0);
    #endif
    #if HN_DIAGNOSTIC == 17
        result=vec3(clamp(0.5+motion/32.0,0.0,1.0),0.5);
    #elif HN_DIAGNOSTIC == 18
        result=vec3(weight);
    #elif HN_DIAGNOSTIC == 20
        // Report the incoming extinction, even if the shutter encoded current.
        result=texelFetch(colortex0,pixel,0).rgb;
    #endif
    gl_FragData[0]=vec4(result,1.0);
}
