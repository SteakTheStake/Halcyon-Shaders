#include "/lib/impacts.glsl"

// Probe four nearby ground points in world space. Reject samples that
// reproject to unrelated silhouettes or to a point far behind the probe.
vec2 hnPuddleTerrain(vec3 view,vec2 stepUV,ivec2 size) {
    vec2 focal=0.5/vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
    vec2 bowl=vec2(0.0);
    float weight=0.0;
    vec3 axisX=mat3(gbufferModelView)*vec3(0.68,0.0,0.0);
    vec3 axisZ=mat3(gbufferModelView)*vec3(0.0,0.0,0.68);
    for (int i=0;i<4;++i) {
        vec3 desired=view+(i==0 ? axisX : i==1 ? -axisX : i==2 ? axisZ : -axisZ);
        if (desired.z>=-0.12) continue;
        vec2 uv=0.5-focal*desired.xy/desired.z;
        if (any(lessThanEqual(uv,vec2(0))) || any(greaterThanEqual(uv,vec2(1)))) continue;
        ivec2 at=ivec2(uv*vec2(size));
        float depth=texelFetch(depthtex1,at,0).r;
        if (depth>=1.0) continue;
        vec3 offset=mat3(gbufferModelViewInverse)*
                    (hnViewPoint((vec2(at)+0.5)*stepUV,depth)-desired);
        float confidence=(1.0-smoothstep(0.19,0.54,length(offset.xz)))*
                         (1.0-smoothstep(0.56,1.25,abs(offset.y)));
        bowl.x+=confidence*smoothstep(0.035,0.27,offset.y);
        bowl.y=max(bowl.y,confidence*smoothstep(0.035,0.27,-offset.y));
        weight+=confidence;
    }
    return vec2(bowl.x/max(2.0,weight),bowl.y);
}

float hnPuddleCoverage(vec2 terrain,float film,float patchMask) {
    // Rain first darkens the rough material. A thin coherent sheet forms
    // later and spreads into low, irregular patches as the rain increases.
    float retention=clamp(0.64*patchMask+0.82*terrain.x-0.70*terrain.y,0.0,1.0);
    return smoothstep(0.28,0.58,film)*smoothstep(0.32,0.60,retention+0.28*film);
}

// Reflections and impacts share the wet top-face receiver. Physical
// coverage stays rough between puddles and coherent on the water sheet.
vec3 hnWetReflection(sampler2D opaque,vec3 dry,vec2 uv,float depth) {
    ivec2 size=textureSize(colortex5,0);
    ivec2 at=clamp(ivec2(uv*vec2(size)),ivec2(0),size-1);
    float code=texelFetch(colortex5,at,0).a;
    if(code<0.507 || code>0.578) return dry;
    float film=clamp((code-0.502)/0.071,0.0,1.0);
    vec3 view=hnViewPoint(uv,depth);
    film*=1.0-smoothstep(15.0,38.0,-view.z);
    if(film<0.035) return dry;

    vec3 relative=(gbufferModelViewInverse*vec4(view,1.0)).xyz;
    vec3 point=hnEffectPos(relative);
    float incidence=abs(relative.y)/max(length(relative),0.01);
    // Coverage stays world-locked. Fade detail when the projected pixel
    // covers most of a puddle or a raindrop's footprint.
    float footprint=-2.0*view.z*gbufferProjectionInverse[1][1]/(viewHeight*max(0.08,incidence));
    #if HN_SURFACE_GRID > 0
        footprint=max(0.5/float(HN_SURFACE_GRID),footprint);
    #endif
    float sheet=0.0;
    if (film>0.28) {
        vec2 world=point.xz+point.y*vec2(0.23,-0.31);
        float patchMask=0.76*hnNoise(world*0.79)+0.24*hnNoise(world*2.7+vec2(5.1,-8.3));
        vec2 terrain=vec2(0.0);
        if (-view.z<24.0 && footprint<0.24) {
            terrain=hnPuddleTerrain(view,1.0/vec2(size),size);
            terrain*=1.0-smoothstep(18.0,24.0,-view.z);
        }
        sheet=hnPuddleCoverage(terrain,film,patchMask);
    }

    vec2 grain=vec2(hnNoise(point.xz*11.2),hnNoise(point.zx*9.5+5.2))-0.5;
    vec2 slope=grain*(mix(0.079,0.015,sheet)*(1.0-smoothstep(0.03,0.16,footprint)));
    slope+=mix(0.20,0.90,sheet)*film*hnRainSlope(point.xz,frameTimeCounter,footprint);
    vec3 n=normalize(vec3(slope.x,1.0,slope.y));
    vec3 incoming=normalize(relative);
    vec3 reflection=reflect(incoming,n);
    float nv=clamp(-dot(incoming,n),0.0,1.0);
    float fresnel=0.0204+0.9796*pow(1.0-nv,5.0);
    float coating=film*mix(0.48,0.94,sheet)*fresnel;
    if (coating<0.007) return dry;
    vec3 sky=hnAir(reflection,hnSunWorld(),rainStrength);
    vec4 trace=hnTrace(opaque,view,reflection);
    vec3 incident=mix(sky,trace.rgb,trace.a*mix(0.36,1.0,sheet));
    return mix(dry,incident,coating);
}
