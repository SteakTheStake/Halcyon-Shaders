// Wrapped longitude in a planet-local frame. The small overlapping strip
// dissolves the join between independently generated left and right edges.
uniform sampler2D hnJet;
uniform sampler2D hnCirrus;
#if HN_END_COMPANIONS == 1
uniform sampler2D hnOceanWorld;
uniform sampler2D hnWeatherDeck;
uniform sampler2D hnRegolith;
uniform sampler2D hnCrater;
#endif

vec2 hnAtlasDirection(vec3 q) {
    vec3 r=normalize(q);
    float az=dot(r.xz,r.xz)<1e-10 ? 0.0 : atan(r.x,r.z);
    return vec2(0.433+az*0.159154943,0.5-asin(clamp(r.y,-1.0,1.0))*0.318309886);
}
vec3 hnMapTap(sampler2D field,vec2 p) {
    vec2 st=vec2(fract(p.x),clamp(p.y,0.002,0.998));
    float u=0.002+0.95*st.x;
    vec3 c=textureLod(field,vec2(u,st.y),0.0).rgb;
    if(st.x<0.048) {
        vec3 side=textureLod(field,vec2(u+0.95,st.y),0.0).rgb;
        c=mix(side,c,smoothstep(0.0,0.048,st.x));
    }
    return c;
}
// Keep subpixel features from crawling on moving satellites and at the limb.
// Some Iris paths expose only level zero for custom textures.
vec3 hnPlanetMap(sampler2D field,vec2 p,float size) {
    vec2 stepUV=size*vec2(0.043,0.078);
    vec3 center=hnMapTap(field,p);
    if(size<0.004) return center;
    vec2 a=vec2(stepUV.x,-0.42*stepUV.y);
    vec2 b=vec2(0.42*stepUV.x,stepUV.y);
    vec3 taps=hnMapTap(field,p-a)+hnMapTap(field,p+a)+hnMapTap(field,p-b)+hnMapTap(field,p+b);
    return mix(center,taps*0.25,0.80*smoothstep(0.004,0.012,size));
}
