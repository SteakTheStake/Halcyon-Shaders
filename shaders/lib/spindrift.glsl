// Lift light from nearby overturning fronts into a wind-swept veil.
// Only a marked water fragment in front of its opaque bed can contribute.
// All distances are measured in blocks at the source's view depth.
uniform sampler2D colortex5;
uniform sampler2D depthtex1;

vec3 hnSpindrift(vec3 hdr,vec2 uv,float z) {
    if(isEyeInWater!=0 || HN_FOAM<=0.0 || HN_WAVE_STRENGTH<=0.0 ||
       cameraPosition.y<50.0 || cameraPosition.y>75.0) return hdr;
    vec4 view=gbufferProjectionInverse*vec4(uv*2.0-1.0,z*2.0-1.0,1.0);
    vec3 ray=view.xyz/max(-view.z,1e-6);
    mat3 toWorld=mat3(gbufferModelViewInverse);
    vec3 worldDir=toWorld*ray;
    float horizon=1.0-smoothstep(0.15,0.54,abs(normalize(worldDir).y));
    if(horizon<=0.0) return hdr;
    float depth=-view.z/max(view.w,1e-6);
    vec3 lift=mat3(gbufferModelView)*vec3(0.51,1.0,0.22);
    vec2 drift=(lift.xy+ray.xy*lift.z)*0.5/
               vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
    ivec2 size=textureSize(colortex5,0);
    float best=0.0;
    vec3 cloud=vec3(0.0);
    for(int i=0;i<5;i++) {
        float spread=0.0038*exp2(1.06*float(i));
        vec2 source=uv-drift*spread;
        ivec2 pixel=ivec2(floor(source*vec2(size)));
        if(any(lessThan(pixel,ivec2(0))) || any(greaterThanEqual(pixel,size))) break;
        vec4 seed=texelFetch(colortex5,pixel,0);
        if(seed.r<0.04 || seed.g>0.001 || seed.b<0.999 || seed.a<0.999) continue;
        float water=texelFetch(depthtex0,pixel,0).r;
        if(water>=texelFetch(depthtex1,pixel,0).r) continue;
        vec4 p=gbufferProjectionInverse*vec4(source*2.0-1.0,water*2.0-1.0,1.0);
        float range=-p.z/max(p.w,1e-6);
        float height=range*spread;
        float air=smoothstep(0.04,0.42,depth-range+lift.z*height);
        float falloff=1.0-smoothstep(0.025,0.22+0.23*rainStrength,height);
        float density=seed.r*air*falloff*smoothstep(1.25,2.85,range);
        if(density>best) {
            best=density;
            cloud=worldDir*(range-lift.z*height);
        }
    }
    if(best<=0.001) return hdr;
    // Two moving densities anchored to the crest depth. Avoid fixed
    // screen noise when the camera pans across the spray.
    vec3 wind=vec3(0.57,0.94,0.24);
    vec3 m=hnEffectPos(cloud)-wind*frameTimeCounter;
    vec2 q=vec2(m.x-0.68*m.z,m.y+0.31*m.x+0.41*m.z);
    float plume=hnNoise(q*6.3);
    float dust=hnNoise(q.yx*19.1+plume*1.76+frameTimeCounter);
    float veil=smoothstep(0.18,0.87,0.57*plume+0.43*dust);
    float opacity=best*horizon*(0.17+0.19*rainStrength+0.51*veil);
    vec3 sun=hnSunWorld();
    vec3 light=hnSkyFill(sun,rainStrength)*1.93+hnDirectLight(sun,rainStrength)*0.79;
    return mix(hdr,light*vec3(0.88,0.95,1.0),opacity);
}
