#ifdef HN_OVERWORLD
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
const bool shadowHardwareFiltering = true;
#ifdef IRIS_FEATURE_SEPARATE_HARDWARE_SAMPLERS
uniform sampler2D shadowtex0;
uniform sampler2DShadow shadowtex0HW;
#define HN_SHADOW_COMPARE shadowtex0HW
#else
uniform sampler2DShadow shadowtex0;
#define HN_SHADOW_COMPARE shadowtex0
#endif

#if HN_LIGHT_GLASS == 1
    uniform sampler2D shadowcolor0;
    #ifdef IRIS_FEATURE_SEPARATE_HARDWARE_SAMPLERS
        uniform sampler2DShadow shadowtex1HW;
        #define HN_OPAQUE_COMPARE shadowtex1HW
    #else
        uniform sampler2DShadow shadowtex1;
        #define HN_OPAQUE_COMPARE shadowtex1
    #endif
#endif

vec3 hnShadowSample(vec3 coord) {
    float lit=textureLod(HN_SHADOW_COMPARE,coord,0.0);
    #if HN_LIGHT_GLASS == 1
        if (lit<1.0) {
            vec4 stain=textureLod(shadowcolor0,coord.xy,0.0);
            // A receiver sees filtered light only in the gap between the
            // first pane and the nearest solid. The second depth test also
            // rejects a wall hidden behind a pane. Undo the pane coverage
            // already carried by a bilinear colour sample at its edges.
            float blocked=1.0-lit;
            float weight=blocked;
            if(stain.a<0.999) {
                float opaque=textureLod(HN_OPAQUE_COMPARE,coord,0.0);
                float pane=(1.0-stain.a)/0.75;
                weight=clamp((opaque-lit)/pane,0.0,1.0);
            }
            return vec3(lit)+min(vec3(blocked),weight*stain.rgb);
        }
    #endif
    return vec3(lit);
}

vec3 hnShadowCoords(vec3 relative) {
    vec4 clip=shadowProjection*shadowModelView*vec4(relative,1.0);
    return 0.5+0.5*clip.xyz/clip.w;
}

vec2 hnShadowPlane(vec3 normal) {
    vec3 n=mat3(shadowModelView)*normal;
    float divisor=sign(n.z)*max(abs(n.z),0.16);
    if (abs(divisor)<0.01) return vec2(0.0);
    vec2 zoom=vec2(shadowProjection[0][0],shadowProjection[1][1]);
    return clamp(-n.xy*(shadowProjection[2][2]/zoom)/divisor,vec2(-3.0),vec2(3.0));
}

// Convert the receiver/blocker separation from orthographic depth to
// world units, then project the apparent light radius into shadow texels.
// Keep the contact reconstruction width independent of source size.
float hnPenumbra(float separation, float worldTexel, float depthScale) {
    float gap=2.0*max(separation,0.0)/max(depthScale,1e-6);
    float angularRadius=0.043;
    #ifdef HN_SKY_GLSL
        if(hnSunWorld().y<0.0) angularRadius=0.040;
    #endif
    #ifdef HN_ORB_SIZE
        angularRadius*=HN_ORB_SIZE;
    #endif
    float spread=gap*angularRadius/max(worldTexel,1e-5);
    return 0.88+spread*inversesqrt(1.0+spread*spread/(4.62*4.62));
}

vec3 hnVisibilityRGB(vec3 pos,vec3 normal,vec3 lightDir) {
    float reach=length(pos)/shadowDistance;
    if (reach>=1.0) return vec3(1.0);
    float texel=1.0/float(shadowMapResolution);
    float nl=dot(normal,lightDir);
    vec3 forward=nl<0.0 ? -normal : normal;
    float worldTexel=2.0*texel/abs(shadowProjection[0][0]);
    #if HN_SHADOW_SAMPLES >= 5
        // Receiver-plane correction below already protects sloping faces.
        // Keep the remaining bias in world texels so a thin contact does
        // not float when the depth range changes.
        float lift=0.09+0.56*(1.0-clamp(abs(nl),0.0,1.0));
        vec3 s=hnShadowCoords(pos+worldTexel*(forward*lift+lightDir*0.10));
    #else
        vec3 s=hnShadowCoords(pos+forward*worldTexel*(0.24+0.44*(1.0-abs(nl)))+lightDir*0.012);
        s.z-=0.32*texel;
    #endif
    float edge=max(max(abs(s.x-0.5),abs(s.y-0.5)),abs(s.z-0.5));
    // Keep the outer blocker taps off the texture seam even if a small
    // map is paired with one of the wide filters in a custom preset.
    #if HN_SHADOW_SAMPLES >= 25
        float border=min(0.495,0.5-6.0*texel);
    #else
        const float border=0.495;
    #endif
    if (edge>=border) return vec3(1.0);
    vec2 plane=hnShadowPlane(normal);
    float fade=max(smoothstep(0.82,1.0,reach),smoothstep(min(0.465,border-0.015),border,edge));
    #if HN_SHADOW_SAMPLES >= 5
        #if HN_SHADOW_SAMPLES >= 36
            const int pairs=6;
        #elif HN_SHADOW_SAMPLES >= 25
            const int pairs=5;
        #elif HN_SHADOW_SAMPLES >= 16
            const int pairs=4;
        #elif HN_SHADOW_SAMPLES >= 9
            const int pairs=3;
        #else
            const int pairs=2;
        #endif
        float spread=1.0;
        #ifdef IRIS_FEATURE_SEPARATE_HARDWARE_SAMPLERS
            // Opposite tap pairs avoid pulling the penumbra to one side.
            // Widen the blocker search along with the reconstruction
            // footprint. Rotating the grid staggers thin post intersections.
            #if HN_SHADOW_SAMPLES >= 25
                const int search=2;
                const mat2 lattice=mat2(1.92,0.57,-0.57,1.92);
            #else
                const int search=1;
                const mat2 lattice=mat2(2.25,0.76,-0.76,2.25);
            #endif
            float blockerSum=0.0;
            float blockers=0.0;
            for (int j=-search;j<=search;++j) for (int i=-search;i<=search;++i) {
                #if HN_SHADOW_SAMPLES < 9
                    if(i!=0 && j!=0) continue;
                #endif
                vec2 offset=texel*(lattice*vec2(i,j));
                float depth=textureLod(shadowtex0,s.xy+offset,0.0).r;
                float separation=max(0.0,s.z+dot(plane,offset)-depth);
                float blocker=min(separation/texel,32.0);
                blocker*=blocker;
                blockerSum+=blocker*separation;
                blockers+=blocker;
            }
            spread=hnPenumbra(blockerSum/max(0.5,blockers),worldTexel,abs(shadowProjection[2][2]))-0.88;
        #endif
        #if defined HN_SKY_SHAPE && HN_SKY_SHAPE == 0
            // Equal-area separable approximation of a circular aperture.
            spread*=0.886227;
        #endif
        #if HN_ECLIPSE > 0 && defined HN_SKY_GLSL
            float eclipse=hnSunWorld().y>0.0 ? hnSolarCoverage() : 0.0;
        #endif
        // Compress very wide projections into the available footprint
        // without a sharp width cutoff. Reserve one texel on each side
        // for the antialiasing filter. A point light has a half-pixel core.
        const float capacity=float((pairs-1)*(pairs-1))-0.25;
        float radius=sqrt(0.25+capacity*spread*spread/(capacity+spread*spread));

        // Limit the shared comparison depth to the nearest point on the
        // receiver plane in each pair. This avoids acne on sloping faces.
        vec3 raw=hnShadowCoords(pos);
        float closest=raw.z+dot(plane,s.xy-raw.xy)-texel*0.01;
        vec2 sub=fract(s.xy*float(shadowMapResolution)-0.5);
        vec2 offsets[pairs], weights[pairs];
        for (int i=0;i<pairs;++i) {
            vec2 a=vec2(float(2*i+1-pairs))-sub;
            vec4 d=vec4(a,a+1.0);
            // Integrate a parabolic footprint over each source interval.
            // Value and first derivative go to zero at both support edges.
            vec4 weight=smoothstep(-1.0,1.0,d+radius)-smoothstep(-1.0,1.0,d-radius);
            #if HN_ECLIPSE > 0 && defined HN_SKY_GLSL
                // Weight each texel before pairing, so a partially occluded
                // aperture stays continuous as adjacent texels change pairs.
                vec2 lunar=d.xz/(radius+0.38)-hnSolarOffset();
                vec2 covered=1.0-smoothstep(0.44,1.22,lunar*lunar);
                weight.xz*=1.0-0.98*covered*smoothstep(0.0,0.28,eclipse)*smoothstep(0.0,1.2,spread);
            #endif
            weights[i]=weight.xy+weight.zw;
            offsets[i]=texel*(a+weight.zw/max(weights[i],vec2(1e-6)));
        }
        vec3 value=vec3(0.0);
        float total=0.0;
        for (int j=0;j<pairs;++j) for (int i=0;i<pairs;++i) {
            vec2 uv=vec2(offsets[i].x,offsets[j].y);
            vec2 lower=(vec2(2*i+1-pairs,2*j+1-pairs)-sub+step(plane,vec2(0.0)))*texel;
            float limit=closest+dot(plane,lower);
            float reference=clamp(s.z+dot(plane,uv),limit-0.40*texel,limit);
            float weight=weights[i].x*weights[j].y;
            total+=weight;
            value+=weight*hnShadowSample(vec3(s.xy+uv,reference));
        }
        return mix(clamp(value/max(total,1e-6),0.0,1.0),vec3(1.0),fade);
    #else
    const mat2 turn=mat2(-0.73737,0.67549,-0.67549,-0.73737);
    const float width=1.42;
    vec3 value=hnShadowSample(s);
    vec2 direction=vec2(0.92,0.39192);
    // Receiver-plane correction keeps the outer taps on a sloping surface.
    for (int i=1;i<HN_SHADOW_SAMPLES;++i) {
        vec2 offset=direction*texel*(width*sqrt((float(i)-0.35)/float(max(1,HN_SHADOW_SAMPLES-1))));
        value+=hnShadowSample(s+vec3(offset,dot(plane,offset)));
        direction=turn*direction;
    }
    return mix(value/float(HN_SHADOW_SAMPLES),vec3(1.0),fade);
    #endif
}

float hnVisibility(vec3 pos,vec3 normal,vec3 lightDir) {
    return dot(hnVisibilityRGB(pos,normal,lightDir),vec3(0.2126,0.7152,0.0722));
}
#endif
