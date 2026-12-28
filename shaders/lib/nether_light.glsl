// All reads happen after the last compute barrier. The map is local to
// this frame, with the fractional camera motion applied only at lookup.
uniform sampler3D hnFloodMap;

vec3 hnNetherField(vec3 cell) {
    vec3 size=vec3(64,32,64);
    vec3 rim=min(cell,size-cell);
    float fade=smoothstep(1.0,6.0,min(rim.x,min(rim.y,rim.z)));
    if(fade<=0.0) return vec3(0.0);
    return textureLod(hnFloodMap,cell/size,0.0).rgb*fade;
}

vec3 hnNetherDiffuse(vec2 uv,float z,float occlusion) {
    if(isEyeInWater>1) return vec3(0.0);
    vec4 tag=texelFetch(colortex5,ivec2(uv*vec2(textureSize(colortex5,0))),0);
    if(tag.a<0.08) return vec3(0.0);
    vec3 pos=mat3(gbufferModelViewInverse)*hnViewPoint(uv,z);
    vec3 face=hnBlockNormal(tag.a);
    vec3 cell=pos+fract(cameraPosition)+vec3(32,16,32);
    // Sample at the first open voxel center, avoiding the far side of a thin wall.
    vec3 light=hnNetherField(cell+face*0.51);
    vec3 albedo=tag.rgb*tag.rgb;
    float visibility=exp(-0.018*length(pos))*(1.0-occlusion)*(1.0-blindness);
    return light*(0.73*albedo+vec3(0.005))*visibility;
}

#if HN_NETHER_LIGHT == 2
vec3 hnNetherHaze(vec2 uv,float z) {
    if(isEyeInWater!=0 || blindness>=1.0) return vec3(0.0);
    vec3 p=mat3(gbufferModelViewInverse)*hnViewPoint(uv,z);
    float d=length(p);
    if(d<0.1) return vec3(0.0);
    vec3 dir=p/d;
    vec3 eye=fract(cameraPosition)+vec3(32,16,32);
    vec3 extent=(vec3(31,15,31)-sign(dir)*(eye-vec3(32,16,32)))/max(abs(dir),vec3(0.001));
    float span=min(d-0.08,min(extent.x,min(extent.y,extent.z)));
    // A smooth fixed quadrature preserves narrow shafts in motion. The
    // final interval always ends at the first opaque surface.
    #if HN_AIR_SAMPLES >= 10
        const int count=HN_AIR_SAMPLES;
    #elif HN_AIR_SAMPLES >= 5
        const int count=6;
    #else
        const int count=4;
    #endif
    float stepSize=span/float(count);
    vec3 glow=vec3(0.0);
    for(int i=0;i<count;++i) {
        float t=(float(i)+0.5)*stepSize;
        vec3 flux=hnNetherField(eye+t*dir);
        glow+=flux*exp(-0.036*t);
    }
    return glow*(0.0031*stepSize*(1.0-blindness));
}
#endif
