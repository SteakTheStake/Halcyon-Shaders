#include "/lib/settings.glsl"
layout(local_size_x=4,local_size_y=4,local_size_z=4) in;
const ivec3 workGroups=ivec3(16,8,16);
#if HN_FLOOD_GI == 1
uniform usampler3D hnMap;
#if HN_FLOOD_STEP % 2 == 0
layout(rgba16f) writeonly uniform image3D hnFloodA;
#define hnTarget hnFloodA
    #if HN_FLOOD_STEP > 0
layout(rgba16f) readonly uniform image3D hnFloodB;
#define hnSource hnFloodB
    #endif
#else
layout(rgba16f) writeonly uniform image3D hnFloodB;
layout(rgba16f) readonly uniform image3D hnFloodA;
#define hnTarget hnFloodB
#define hnSource hnFloodA
#endif
void main() {
    ivec3 cell=ivec3(gl_GlobalInvocationID);
    uint material=texelFetch(hnMap,cell,0).r;
    vec3 radiance=material==4u ? vec3(1.7,0.75,0.25)
                  : material==5u ? vec3(0.17,1.02,1.40) : vec3(0.0);
    #if HN_FLOOD_STEP > 0
        if (material!=3u && material!=4u && material!=5u && material!=6u) {
            vec3 sum=vec3(0.0);
            vec3 peak=vec3(0.0);
            const ivec3 faces[6]=ivec3[6](ivec3(1,0,0),ivec3(-1,0,0),ivec3(0,1,0),
                                          ivec3(0,-1,0),ivec3(0,0,1),ivec3(0,0,-1));
            for (int side=0;side<6;++side) {
                ivec3 at=cell+faces[side];
                if (any(lessThan(at,ivec3(0))) || any(greaterThanEqual(at,ivec3(64,32,64)))) continue;
                vec3 incoming=imageLoad(hnSource,at).rgb;
                sum+=incoming;
                peak=max(peak,incoming);
            }
            // Limit transport to a weighted share of the incident radiance.
            // Water attenuates red before it is passed to the next cell.
            radiance=mix(peak,sum/6.0,0.51)*0.77;
            if (material>=128u) radiance*=vec3(0.64,0.83,0.90);
        }
    #endif
    imageStore(hnTarget,cell,vec4(radiance,1.0));
}
#else
void main() {}
#endif
