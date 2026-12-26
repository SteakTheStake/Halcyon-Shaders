// History pairs use exactly representable half-float stamps. Each metadata
// entry holds positive view depth, frame + cardinal normal, surface key and
// the second raw luminance moment. Samples use the matching opaque pixel.
uniform sampler2D colortex12;
uniform sampler2D colortex13;

float hnSurfaceKey(vec3 color) {
    return dot(floor(clamp(color,0.0,1.0)*7.0+0.5),vec3(1,8,64));
}

float hnHistoryStamp(float id,int frame) {
    return floor(id*6.0+0.5)+8.0*float(frame%128);
}

vec2 hnReceiverUV(ivec2 at,ivec2 grid,ivec2 fullSize) {
    return (floor((vec2(at)+0.5)*vec2(fullSize)/vec2(grid))+0.5)/vec2(fullSize);
}

float hnHistoryVariance(vec3 color,float moment) {
    #if HN_TRACE_GI == 4
        // Reservoir replay keeps the running squared innovation directly.
        return moment;
    #else
    float y=hnLuma(color);
    return max(0.0,moment-y*y);
    #endif
}
