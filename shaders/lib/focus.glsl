float hnFocusDepth(sampler2D depthImage,vec2 uv) {
    float depth=textureLod(depthImage,uv,0.0).r;
    if (depth>=0.999999) return 1024.0;
    vec4 point=gbufferProjectionInverse*vec4(uv*2.0-1.0,depth*2.0-1.0,1.0);
    return clamp(-point.z/max(1e-6,point.w),0.10,1024.0);
}

float hnCircleOfConfusion(float distance,float viewHeightPixels) {
    float focus=HN_FOCUS_DISTANCE;
    float aperture=0.011*viewHeightPixels*HN_APERTURE;
    return clamp(aperture*(distance-focus)/max(distance,0.22),-23.0,23.0);
}

// The focus scale is a camera setting. A close focus slightly enlarges
// the image, without time-dependent zoom or a view outside the source.
vec2 hnLensUV(vec2 uv) {
    #if HN_FILM == 1 && HN_LENS_STYLE > 0 && HN_DIAGNOSTIC == 0
        float travel=clamp(2.0/HN_FOCUS_DISTANCE,0.0,1.0);
        float breathing=HN_LENS_STYLE==1 ? 0.008 : 0.014;
        return 0.5+(uv-0.5)*(1.0-breathing*travel*min(1.0,HN_APERTURE));
    #else
        return uv;
    #endif
}

// Taper lateral chromatic aberration to zero at the optical axis. Cap
// the fringe at roughly a pixel even for a 4K export. At defocused points
// the pupil average attenuates this center sample along with the source.
vec3 hnLensColor(sampler2D radiance,vec2 uv,vec3 source) {
    #if HN_FILM == 1 && HN_LENS_STYLE > 0 && HN_DIAGNOSTIC == 0
        vec2 size=vec2(textureSize(radiance,0));
        vec2 radial=2.0*uv-1.0;
        float r2=dot(radial,radial);
        float coefficient=HN_LENS_STYLE==1 ? 0.36 : 0.63;
        vec2 shift=radial*min(r2,1.65)*coefficient/size;
        vec2 margin=0.5/size;
        float r=textureLod(radiance,clamp(uv+shift,margin,1.0-margin),0.0).r;
        float b=textureLod(radiance,clamp(uv-shift,margin,1.0-margin),0.0).b;
        source.rb=mix(source.rb,vec2(r,b),0.76);
    #endif
    return source;
}

// At the image edge the barrel clips the pupil. Map a circular sample to
// the intersection of two shifted apertures in radial and tangential axes.
// The rationalized chord width stays finite at the tips of the cat's eye.
vec2 hnPupil(vec2 unit,vec2 radial,float clipAmount) {
    #if HN_FILM == 1 && HN_LENS_STYLE > 0 && HN_DIAGNOSTIC == 0
        vec2 tangent=vec2(-radial.y,radial.x);
        float v=dot(unit,tangent);
        float scale=1.0-clipAmount*clipAmount;
        float chord=sqrt(max(0.0,1.0-v*v));
        float width=scale*chord/max(1e-4,sqrt(max(0.0,1.0-scale*v*v))+clipAmount);
        unit=radial*(dot(unit,radial)*width)+tangent*(v*sqrt(scale));
        #if HN_LENS_STYLE == 1
            unit*=vec2(0.78,1.25);
        #endif
    #endif
    return unit;
}

vec3 hnFocusResolve(sampler2D radiance,sampler2D depthImage,vec2 uv,vec3 source) {
    vec2 size=vec2(textureSize(radiance,0));
    float depth=hnFocusDepth(depthImage,uv);
    float centerBlur=hnCircleOfConfusion(depth,size.y);
    float radius=max(3.0,abs(centerBlur));
    const mat2 turn=mat2(-0.73737,0.67549,-0.67549,-0.73737);
    vec2 angle=vec2(0.932,0.362);
    vec3 blur=source;
    float total=1.0;
    #if HN_FILM == 1 && HN_LENS_STYLE > 0 && HN_DIAGNOSTIC == 0
        const int count=20;
        vec2 fromAxis=(uv-0.5)*size;
        float dist=length(fromAxis);
        vec2 radial=dist>1e-4 ? fromAxis/dist : vec2(1.0,0.0);
        float rolloff=smoothstep(0.14,1.0,2.0*dist/length(size));
        float clipAmount=rolloff*(HN_LENS_STYLE==1 ? 0.35 : 0.55);
    #else
        const int count=12;
        vec2 radial=vec2(1.0,0.0);
        float clipAmount=0.0;
    #endif
    for (int i=0;i<count;++i) {
        float ring=sqrt((float(i)+0.50)/float(count));
        vec2 offset=hnPupil(angle*ring,radial,clipAmount);
        ring*=radius;
        vec2 sampleUV=uv+offset*radius/size;
        angle=turn*angle;
        if (any(lessThan(sampleUV,vec2(0.0))) || any(greaterThan(sampleUV,vec2(1.0)))) continue;
        float sampleDepth=hnFocusDepth(depthImage,sampleUV);
        float sampleBlur=hnCircleOfConfusion(sampleDepth,size.y);
        // In-focus foreground occludes the far blur footprint. A blurred
        // near sample may spread across a farther edge within its own disc.
        bool nearer=sampleDepth<depth-max(0.045,0.020*depth);
        float limit=nearer ? abs(sampleBlur) : min(abs(sampleBlur),abs(centerBlur));
        if (!nearer && centerBlur<0.0 && sampleDepth>depth+max(0.045,0.020*depth)) continue;
        float weight=smoothstep(ring-0.6,ring+0.9,limit);
        if (weight<=0.0) continue;
        blur+=textureLod(radiance,sampleUV,0.0).rgb*weight;
        total+=weight;
    }
    return blur/total;
}
