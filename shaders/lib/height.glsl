#include "/lib/masonry.glsl"
// World-space height used by the ray and mesh paths. Keep the low band
// resolvable on a subdivided block. Fine slopes live in surface.glsl.
vec3 hnDepthWorld(vec3 relative) {
    vec3 local=relative+fract(cameraPosition);
    return mod(mod(floor(cameraPosition),1024.0)+floor(local)+512.0,1024.0)+fract(local)-512.0;
}
float hnDepthScale(int id) {
    if(hnMasonry(id)) return hnMasonryDepth(id);
    if(hnBark(id)) return 0.041;
    if(hnTimberBlock(id) || id==128 || id==162) return 0.012;
    if(id==151 || id==155 || id==158 || id==160) return 0.008;
    if(id==111 || id==156 || id==153 || id==114) return 0.017;
    return id==135 || id==154 || id==159 ? 0.035 : 0.029;
}
vec2 hnDepthPlane(int id,vec3 p,vec3 face) {
    vec2 uv=abs(face.y)>0.7 ? p.xz : (abs(face.x)>0.7 ? p.zy : p.xy);
    if(hnMasonry(id)) return uv;
    if(hnBark(id) && abs(dot(face,hnTrunkAxis(id)))<0.5) {
        if(abs(face.y)>0.7 ? hnTrunkAxis(id).x>0.5 : hnTrunkAxis(id).y<0.5)
            uv=uv.yx;
        return uv*vec2(5.1,1.15);
    }
    return mat2(0.8,0.6,-0.6,0.8)*uv*3.1;
}
float hnDepthHeight(vec2 p) {
    float ridge=hnNoise(p);
    float grain=hnNoise(p*2.18+vec2(ridge,-ridge)*0.58);
    return smoothstep(0.08,0.93,0.64*ridge+0.36*grain);
}
float hnSurfaceHeight(int id,vec2 p) {
    if(hnMasonry(id)) return hnMasonryHeight(id,p);
    return hnDepthHeight(p);
}
float hnDepthFade(vec3 point,vec2 uv,vec2 midpoint,vec2 radius) {
    vec2 d=abs(uv-midpoint)/max(radius,vec2(1e-7));
    float border=1.0-max(d.x,d.y);
    return smoothstep(0.004,0.23,border)*(1.0-smoothstep(4.0,10.0,length(point)));
}
