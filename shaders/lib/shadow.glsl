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

float hnPenumbra(float separation, float worldTexel, float depthScale) {
    float height=2.0*separation/max(depthScale,1e-6);
    return clamp(0.88 + 0.024*height/max(worldTexel,1e-5),0.88,5.5);
}

vec3 hnVisibilityRGB(vec3 pos,vec3 normal,vec3 lightDir) {
    float reach=length(pos)/shadowDistance;
    if (reach>=1.0) return vec3(1.0);
    float texel=1.0/float(shadowMapResolution);
    float nl=dot(normal,lightDir);
    vec3 forward=nl<0.0 ? -normal : normal;
    float worldTexel=2.0*texel/abs(shadowProjection[0][0]);
    vec3 s=hnShadowCoords(pos+forward*worldTexel*(0.24+0.44*(1.0-abs(nl)))+lightDir*0.012);
    float edge=max(max(abs(s.x-0.5),abs(s.y-0.5)),abs(s.z-0.5));
    if (edge>=0.495) return vec3(1.0);
    s.z-=0.32*texel;
    vec2 plane=hnShadowPlane(normal);
    float fade=max(smoothstep(0.82,1.0,reach),smoothstep(0.465,0.495,edge));
    const mat2 turn=mat2(-0.73737,0.67549,-0.67549,-0.73737);
    float width=1.42;
    #if defined IRIS_FEATURE_SEPARATE_HARDWARE_SAMPLERS && HN_SHADOW_SAMPLES >= 9
        // Tiny separations appear as a sample crosses a blocker edge.
        // Give them continuous weight so they cannot abruptly dilute the
        // height estimate and step the penumbra across a flat receiver.
        float blockerSum=0.0;
        float blockers=0.0;
        vec2 searchDirection=vec2(0.93,0.36756);
        for (int i=0;i<8;++i) {
            vec2 offset=texel*searchDirection*(0.62+0.92*sqrt(float(i)));
            float depth=textureLod(shadowtex0,s.xy+offset,0.0).r;
            float separation=s.z+dot(plane,offset)-depth;
            float blocker=clamp(separation/texel,0.0,32.0);
            blocker*=blocker;
            blockerSum+=blocker*max(separation,0.0);
            blockers+=blocker;
            searchDirection=turn*searchDirection;
        }
        width=hnPenumbra(blockerSum/max(0.5,blockers),worldTexel,abs(shadowProjection[2][2]));
    #endif
    #if HN_SHADOW_SAMPLES >= 9
        // Pair adjacent shadow texels analytically. A bilinear hardware
        // comparison integrates each 2x2 group in one lookup. Both the value
        // and slope of the weight reach zero where a texel leaves the kernel.
        #if HN_SHADOW_SAMPLES >= 16
            const int pairs=4;
        #else
            const int pairs=3;
        #endif
        float spread=width-0.88;
        #ifdef HN_ORB_SIZE
            spread*=HN_ORB_SIZE;
        #endif
        float radius=min(float(pairs),1.46+0.84*spread);
        #if HN_ECLIPSE > 0 && defined HN_SKY_GLSL
            float eclipse=hnSunWorld().y>0.0 ? hnSolarCoverage() : 0.0;
        #endif
        // A hardware lookup shares one reference depth across four texels.
        // Cap it at the nearest receiver depth in that pair. Very thin
        // occluders at slopes above 5:1 can still fall inside that interval.
        vec3 raw=hnShadowCoords(pos);
        float closest=raw.z+dot(plane,s.xy-raw.xy)-texel*0.01;
        vec2 sub=fract(s.xy*float(shadowMapResolution)-0.5);
        vec2 offsets[pairs], weights[pairs];
        float total=0.0;
        for (int i=0;i<pairs;++i) {
            vec2 a=vec2(float(2*i+1-pairs))-sub;
            vec4 d=vec4(a,a+1.0)/radius;
            vec4 weight=max(vec4(0.0),1.0-d*d);
            weight*=weight;
            weights[i]=weight.xy+weight.zw;
            offsets[i]=texel*(a+weight.zw/max(weights[i],vec2(1e-6)));
        }
        vec3 value=vec3(0.0);
        for (int j=0;j<pairs;++j) for (int i=0;i<pairs;++i) {
            vec2 uv=vec2(offsets[i].x,offsets[j].y);
            vec2 lower=(vec2(2*i+1-pairs,2*j+1-pairs)-sub+step(plane,vec2(0.0)))*texel;
            float limit=closest+dot(plane,lower);
            float reference=clamp(s.z+dot(plane,uv),limit-0.40*texel,limit);
            float weight=weights[i].x*weights[j].y;
            #if HN_SKY_SHAPE == 0 || HN_ECLIPSE > 0
                // The gap between actual cutout texels acts as a pinhole.
                // Integrate over the source in the shadow camera, reducing
                // the far corners of the separable filter for round suns.
                vec2 disk=uv/(texel*radius);
                #if defined HN_SKY_SHAPE && HN_SKY_SHAPE == 0
                    weight*=1.0-smoothstep(0.54,1.16,dot(disk,disk));
                #endif
                #if HN_ECLIPSE > 0 && defined HN_SKY_GLSL
                    vec2 lunar=disk-vec2(hnSolarOffset(),0.0);
                    float covered=1.0-smoothstep(0.44,1.22,dot(lunar,lunar));
                    weight*=1.0-0.98*covered*smoothstep(0.0,0.28,eclipse)*smoothstep(0.0,1.2,spread);
                #endif
            #endif
            total+=weight;
            value+=weight*hnShadowSample(vec3(s.xy+uv,reference));
        }
        return mix(clamp(value/max(total,1e-6),0.0,1.0),vec3(1.0),fade);
    #else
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
