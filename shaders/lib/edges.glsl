// Estimate silhouette coverage from reciprocal distance. On a single flat
// face the stored depth is affine, even for a steeply slanted block top.
// No jitter, reprojection, displacement or previous-frame color is needed.
vec3 hnEdgeResolve(sampler2D source,sampler2D depth,vec2 uv,vec3 center,float strength) {
    ivec2 size=textureSize(depth,0);
    ivec2 p=ivec2(uv*vec2(size));
    if(any(lessThan(p,ivec2(1))) || any(greaterThanEqual(p,size-1))) return center;
    ivec2 x=ivec2(1,0), y=ivec2(0,1);
    float z=texelFetch(depth,p,0).x;
    vec4 delta=vec4(texelFetch(depth,p-x,0).x,texelFetch(depth,p+x,0).x,
                    texelFetch(depth,p-y,0).x,texelFetch(depth,p+y,0).x)-z;
    // Test both second differences first. Most fragments stop here.
    float tolerance=max(0.000002,0.014*(1.0-z));
    vec2 kink=abs(delta.xz+delta.yw);
    if(max(kink.x,kink.y)<=tolerance) return center;
    vec4 rim=smoothstep(tolerance,3.0*tolerance,min(abs(delta),kink.xxyy));
    // A straight edge that follows the pixel grid needs no coverage
    // correction. Look for turns or gaps at either end of each shared edge.
    vec4 diag=vec4(texelFetch(depth,p-x-y,0).x,texelFetch(depth,p+x-y,0).x,
                   texelFetch(depth,p-x+y,0).x,texelFetch(depth,p+x+y,0).x);
    vec4 across=smoothstep(tolerance,3.0*tolerance,abs(diag-z));
    vec4 breaks=1.0-min(across.xyxz,across.zwyw);
    float count=dot(rim,vec4(1.0));
    if(count<0.001) return center;
    float corners=max(rim.x,rim.y)*max(rim.z,rim.w);
    float narrow=max(rim.x*rim.y,rim.z*rim.w);
    // A single open diagonal at a corner indicates a shallow staircase,
    // two indicate a diagonal or convex tip with more area inside the pixel.
    float turns=dot(rim,breaks);
    float stepArea=mix(0.45,0.20,clamp(turns-1.0,0.0,1.0));
    float cover=max(0.055*turns,max(stepArea*corners,0.30*narrow));
    float blend=strength*min(0.46,cover);
    if(blend<0.001) return center;
    // Limit the footprint of very bright emitters with reversible
    // luminance compression. Restore HDR before the film response.
    vec3 a=texelFetch(source,p-x,0).rgb;
    vec3 b=texelFetch(source,p+x,0).rgb;
    vec3 c=texelFetch(source,p-y,0).rgb;
    vec3 d=texelFetch(source,p+y,0).rgb;
    vec4 luma=vec4(hnLuma(a),hnLuma(b),hnLuma(c),hnLuma(d));
    vec4 w=(blend/count)*rim/max(vec4(1.0),2.0*luma);
    float keep=(1.0-blend)/max(1.0,2.0*hnLuma(center));
    return (center*keep+a*w.x+b*w.y+c*w.z+d*w.w)/(keep+dot(w,vec4(1.0)));
}
