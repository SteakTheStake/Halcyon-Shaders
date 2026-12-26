#if HN_LOCAL_REFLECTIONS == 1
#include "/lib/local_light_grid.glsl"

uniform usampler3D hnMap;
#if HN_FLOOD_GI == 1
    uniform sampler3D hnFloodMap;
#endif

// A local fallback for directions missing the opaque frame. The field
// contains surface classes, not a copy of material albedo or visible color.
// A blank cell is inconclusive, never a license to inject skylight.
vec4 hnLocalReflectionRay(vec3 start,vec3 ray) {
    ivec3 cell=ivec3(floor(start));
    ivec3 stepCell=ivec3(sign(ray));
    vec3 stride=1.0/max(abs(ray),vec3(1e-7));
    vec3 edge=mix(fract(start),1.0-fract(start),greaterThan(ray,vec3(0)));
    vec3 t=mix(vec3(1e8),edge*stride,notEqual(stepCell,ivec3(0)));
    float distanceIn=0.0;
    vec3 transmission=vec3(1);
    for(int i=0;i<28;++i) {
        if(any(lessThan(cell,ivec3(0))) || any(greaterThanEqual(cell,hnOccupancySize))) break;
        float distanceOut=min(t.x,min(t.y,t.z));
        uint id=texelFetch(hnMap,cell,0).r;
        if(id==3u || id==6u || id==4u || id==5u) {
            // Avoid looking through the receiver if a perturbed normal has
            // moved the launch point to the wrong side of a face.
            if(i==0) break;
            vec3 margin=min(vec3(cell)+0.5,vec3(hnOccupancySize-cell)-0.5);
            float coverage=smoothstep(0.5,3.5,min(margin.x,min(margin.y,margin.z)));
            coverage*=1.0-smoothstep(9.0,15.0,distanceIn);
            coverage*=smoothstep(0.0,0.12,distanceOut-distanceIn);
            vec3 light=vec3(0.0);
            if(id==4u) light=vec3(2.28,1.07,0.405);
            else if(id==5u) light=vec3(0.21,1.22,1.64);
            #if HN_FLOOD_GI == 1
                else {
                    // Use the empty side of the wall, never a footprint
                    // spanning the wall and a light behind it.
                    vec3 nearPoint=start+ray*max(0.0,distanceIn-0.02);
                    ivec3 address=clamp(ivec3(floor(nearPoint)),ivec3(0),hnOccupancySize-1);
                    light=texelFetch(hnFloodMap,address,0).rgb*0.29;
                }
            #endif
            return vec4(light*transmission,coverage);
        }
        if(id==1u) transmission*=0.82;
        if(id>=128u) transmission*=exp(-vec3(0.22,0.08,0.04)*(distanceOut-distanceIn));
        if(distanceOut>15.0) break;
        bvec3 crossed=lessThanEqual(t,vec3(distanceOut+1e-6));
        cell+=stepCell*ivec3(crossed);
        t+=mix(vec3(0.0),stride,crossed);
        distanceIn=distanceOut;
    }
    return vec4(0);
}

// Origin and direction are camera-relative world coordinates. Blend the
// returned RGBA against the environment before applying on-screen hits.
vec4 hnLocalReflection(vec3 relative,vec3 reflectedWorld,float rough) {
    vec3 start=relative+fract(cameraPosition)+vec3(hnOccupancyOrigin);
    vec3 margin=min(start,vec3(hnOccupancySize)-start);
    float cover=smoothstep(0.5,3.5,min(margin.x,min(margin.y,margin.z)));
    if(cover<=0.0 || rough>=0.76) return vec4(0);
    vec4 center=hnLocalReflectionRay(start,reflectedWorld);
    #if HN_REFLECT_STEPS >= 16
        float blur=smoothstep(0.13,0.35,rough);
        if(blur>0.0) {
            vec3 axis=abs(reflectedWorld.y)<0.91 ? vec3(0,1,0) : vec3(1,0,0);
            vec3 u=normalize(cross(axis,reflectedWorld))*rough*rough*0.48;
            vec3 v=cross(reflectedWorld,u);
            vec3 sum=center.rgb*center.a;
            float valid=center.a;
            for(int i=0;i<4;++i) {
                vec3 offset=i<2 ? u : v;
                vec3 ray=normalize(reflectedWorld+((i%2)==0 ? offset : -offset));
                vec4 side=hnLocalReflectionRay(start,ray);
                sum+=side.rgb*side.a*blur;
                valid+=side.a*blur;
            }
            center=vec4(sum/max(valid,0.0001),valid/(1.0+4.0*blur));
        }
    #endif
    center.a*=cover*(1.0-smoothstep(0.36,0.76,rough));
    return center;
}
#endif
