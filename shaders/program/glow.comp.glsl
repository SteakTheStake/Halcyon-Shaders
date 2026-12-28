#include "/lib/settings.glsl"
layout(local_size_x=4,local_size_y=4,local_size_z=4) in;
const ivec3 workGroups=ivec3(16,8,16);

#if HN_NETHER_LIGHT > 0
// The Nether owns the same storage used for sunlit worlds' flood fill.
// Alpha marks a source or wall. It keeps the emitters fixed and prevents
// propagation through rock without reading the occupancy atlas every step.
#if HN_GLOW_STEP % 2 == 0
    layout(rgba16f) writeonly uniform image3D hnFloodA;
    #define hnDestination hnFloodA
    #if HN_GLOW_STEP > 0
        layout(rgba16f) readonly uniform image3D hnFloodB;
        #define hnPrevious hnFloodB
    #endif
#else
    layout(rgba16f) writeonly uniform image3D hnFloodB;
    layout(rgba16f) readonly uniform image3D hnFloodA;
    #define hnDestination hnFloodB
    #define hnPrevious hnFloodA
#endif

#if HN_GLOW_STEP == 0
uniform usampler3D hnMap;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;

vec3 hnNetherSource(uint id,ivec3 cell) {
    vec3 p=floor(cameraPosition)+vec3(cell-ivec3(32,16,32));
    // Integer cycles per hour avoid a step when the Iris clock wraps.
    float cycle=mod(frameTimeCounter,3600.0)*(6.28318530718/3600.0);
    if(id==102u) {
        // Low spatial frequencies model the total flux of each square of
        // lava. Screen-space exchange retains the much finer moving cracks.
        float phase=dot(p,vec3(0.94,0.42,-0.61));
        float surge=sin(phase+cycle*905.0)*sin(p.z*0.71-cycle*562.0);
        return (vec3(2.85,0.73,0.145)+vec3(0.46,0.22,0.045)*surge)*HN_LAVA_INTENSITY;
    }
    if(id==113u) return vec3(0.93,0.17,0.036)*HN_LAVA_INTENSITY;
    if(id==104u) return vec3(3.1,1.82,0.74);
    if(id==108u) return vec3(0.12,1.68,2.62);
    if(id==122u || id==123u) {
        float wind=sin(cycle*2750.0+dot(p,vec3(1.5,2.7,2.2)));
        return vec3(2.30,0.82,0.21)*(id==122u ? 0.38 : 1.0)*(1.0+0.07*wind);
    }
    if(id==184u) return vec3(1.19,0.18,2.63);
    if(id==185u) return vec3(0.013,0.32,0.39);
    if(id==186u) return vec3(0.49,0.046,0.082);
    return vec3(0.0);
}
#endif

void main() {
    ivec3 at=ivec3(gl_GlobalInvocationID);
    #if HN_GLOW_STEP == 0
        uint id=texelFetch(hnMap,at,0).r;
        vec4 result=vec4(0.0);
        if(id!=0u) result=vec4(hnNetherSource(id,at),1.0);
    #else
        vec4 result=imageLoad(hnPrevious,at);
        if(result.a<0.5) {
            const ivec3 axes[6]=ivec3[6](ivec3(1,0,0),ivec3(-1,0,0),
                ivec3(0,1,0),ivec3(0,-1,0),ivec3(0,0,1),ivec3(0,0,-1));
            vec3 sum=vec3(0.0), peak=vec3(0.0);
            for(int i=0;i<6;++i) {
                ivec3 q=at+axes[i];
                if(any(lessThan(q,ivec3(0))) || any(greaterThanEqual(q,ivec3(64,32,64)))) continue;
                vec3 ray=imageLoad(hnPrevious,q).rgb;
                sum+=ray;
                peak=max(peak,ray);
            }
            // A large luminous lake fills more of a hemisphere than a
            // point source. Neither can amplify its own light in a cavity.
            result.rgb=0.88*mix(peak,sum/6.0,0.43);
        }
    #endif
    imageStore(hnDestination,at,result);
}
#else
void main() {}
#endif
