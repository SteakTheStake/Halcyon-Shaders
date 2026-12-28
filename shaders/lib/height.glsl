#include "/lib/masonry.glsl"
#include "/lib/courses.glsl"
// World-space height used by the ray and mesh paths. Keep the low band
// resolvable on a subdivided block. Fine slopes live in surface.glsl.
vec3 hnDepthWorld(vec3 relative) {
    vec3 local=relative+fract(cameraPosition);
    return mod(mod(floor(cameraPosition),1024.0)+floor(local)+512.0,1024.0)+fract(local)-512.0;
}
float hnDepthScale(int id) {
    if(hnMasonry(id)) return hnMasonryDepth(id);
    if(hnCobble(id)) return hnCobbleDepth;
    if(id==128) return hnBoardDepth;
    if(hnBark(id)) return 0.041;
    if(hnTimberBlock(id) || id==162) return 0.018;
    if(id==151 || id==155 || id==158 || id==160) return 0.013;
    if(id==111 || id==156 || id==164) return 0.025;
    if(id==114 || id==153 || id==152) return 0.020;
    if(id==135 || id==154 || id==159) return 0.057;
    if(id==157 || id==137 || id==163) return 0.066;
    if(id==110 || id==126 || id==127 || id==129 || id==150) return 0.055;
    return 0.046;
}
vec2 hnDepthPlane(int id,vec3 p,vec3 face) {
    vec2 uv=abs(face.y)>0.7 ? p.xz : (abs(face.x)>0.7 ? p.zy : p.xy);
    if(hnCrafted(id)) return uv;
    if(hnBark(id) && abs(dot(face,hnTrunkAxis(id)))<0.5) {
        if(abs(face.y)>0.7 ? hnTrunkAxis(id).x>0.5 : hnTrunkAxis(id).y<0.5)
            uv=uv.yx;
        return uv*vec2(5.1,1.15);
    }
    // These transformations stay linear so the ray direction, tangent
    // derivatives and vertex positions all describe the very same field.
    if(id==162) return uv*vec2(1.46,5.2);
    if(id==161) return uv*vec2(5.3,1.67);
    if(id==129) return uv*vec2(1.87,4.6);
    vec2 q=mat2(0.8,0.6,-0.6,0.8)*uv;
    if(id==111 || id==156 || id==164) return q*vec2(1.67,3.65);
    if(id==114 || id==153) return q*1.94;
    if(id==157 || id==137 || id==163) return q*4.15;
    return q*3.1;
}
float hnDepthHeight(vec2 p) {
    float ridge=hnNoise(p);
    float grain=hnNoise(p*2.18+vec2(ridge,-ridge)*0.58);
    return smoothstep(0.08,0.93,0.64*ridge+0.36*grain);
}
float hnSurfaceHeight(int id,vec2 p) {
    if(hnMasonry(id)) return hnMasonryHeight(id,p);
    vec2 unused;
    if(hnCobble(id)) return hnCobbleCourse(p,unused).w;
    if(id==128) return hnBoardCourse(p,unused).w;
    return hnDepthHeight(p);
}
float hnReliefRange(vec3 point) {
    return 1.0-smoothstep(6.0,17.0,length(point));
}
float hnDepthFade(vec3 point,vec2 uv,vec2 midpoint,vec2 radius) {
    vec2 d=abs(uv-midpoint)/max(radius,vec2(1e-7));
    float border=1.0-max(d.x,d.y);
    return smoothstep(0.004,0.23,border)*hnReliefRange(point);
}
