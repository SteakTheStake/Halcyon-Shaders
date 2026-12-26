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

vec3 hnFocusResolve(sampler2D radiance,sampler2D depthImage,vec2 uv,vec3 source) {
    vec2 size=vec2(textureSize(radiance,0));
    float depth=hnFocusDepth(depthImage,uv);
    float centerBlur=hnCircleOfConfusion(depth,size.y);
    float radius=max(3.0,abs(centerBlur));
    const mat2 turn=mat2(-0.73737,0.67549,-0.67549,-0.73737);
    vec2 angle=vec2(0.932,0.362);
    vec3 blur=source;
    float total=1.0;
    for (int i=0;i<12;++i) {
        float ring=radius*sqrt((float(i)+0.50)/12.0);
        vec2 sampleUV=uv+angle*ring/size;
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
