#include "/lib/transmission.glsl"
#include "/lib/local_light_grid.glsl"

uniform usampler3D hnMap;
uniform usampler3D hnEmitterMap;

bool hnLampRay(vec3 origin, vec3 target) {
    vec3 ray = target-origin;
    ivec3 cell = ivec3(floor(origin));
    ivec3 goal = ivec3(floor(target));
    ivec3 stepCell = ivec3(sign(ray));
    vec3 inverseRay = 1.0/max(abs(ray),vec3(1e-6));
    vec3 boundary = mix(fract(origin),1.0-fract(origin),greaterThan(ray,vec3(0.0)));
    vec3 crossing = mix(vec3(1e6),boundary*inverseRay,notEqual(stepCell,ivec3(0)));
    for (int stepIndex=0; stepIndex<24; ++stepIndex) {
        ivec3 address = cell+hnOccupancyOrigin;
        if (any(lessThan(address,ivec3(0))) ||
            any(greaterThanEqual(address,hnOccupancySize))) return false;
        uint occupant=texelFetch(hnMap,address,0).r;
        if (occupant==3u || occupant==6u) return false;
        if (all(equal(cell,goal))) return true;
        float next = min(crossing.x,min(crossing.y,crossing.z));
        if (next > 1.000001) return false;
        // Simultaneous crossings enter the diagonal cell without a spurious side hit.
        bvec3 axes = lessThanEqual(crossing,vec3(next+1e-6));
        cell += stepCell*ivec3(axes);
        crossing += mix(vec3(0.0),inverseRay,axes);
    }
    return false;
}

// Samples are tied to the emitter block. No view-dependent basis switch
// can turn a shadow edge by ninety degrees as the receiver moves.
float hnLampVisibility(vec3 start,vec3 center,float radius) {
    // Vary the source footprint with the same radius as the specular lobe.
    // Rays converge at the receiver. A blocker resting on it has almost
    // no penumbra, while a separated one covers a fraction of the source.
    float width=radius*mix(0.48,1.0,smoothstep(1.0,6.0,length(center-start)));
    vec3 a=width*vec3( 0.68, 0.51, 0.49);
    vec3 b=width*vec3(-0.49,-0.68, 0.51);
    vec3 c=width*vec3(-0.68, 0.68,-0.49);
    vec3 d=width*vec3( 0.49,-0.51,-0.51);
    float hits = float(hnLampRay(start,center+a))+float(hnLampRay(start,center+b))
               + float(hnLampRay(start,center+c))+float(hnLampRay(start,center+d));
    #if HN_SHADOW_SAMPLES >= 9
        // Resolve partially covered emitters with the opposite tetrahedron.
        // The oblique offsets give intermediate levels even on axial walls.
        if (hits>0.0 && hits<4.0) {
            vec3 narrow=width*vec3(0.31,0.22,0.36);
            hits += float(hnLampRay(start,center-narrow))
                  + float(hnLampRay(start,center+narrow*vec3(1,1,-1)))
                  + float(hnLampRay(start,center+narrow*vec3(1,-1,1)))
                  + float(hnLampRay(start,center+narrow*vec3(-1,1,1)));
            return hits*0.125;
        }
    #endif
    return hits*0.25;
}

float hnLampVisibility(vec3 start,vec3 center) {
    return hnLampVisibility(start,center,0.26);
}

// Convolve the microfacet slope width with the angular size of a lamp.
// The broadened distribution has a finite peak even on polished blocks.
vec3 hnLampHighlight(vec3 normal,vec3 view,vec3 direction,float roughness,
                     vec3 f0,float radius,float distance2) {
    vec3 sumDir=view+direction;
    vec3 halfDir=sumDir*inversesqrt(max(1e-6,dot(sumDir,sumDir)));
    float nh=clamp(dot(normal,halfDir),0.0,1.0);
    float vh=clamp(dot(view,halfDir),0.0,1.0);
    float variance=radius*radius/max(0.06,4.0*distance2);
    float a=roughness*roughness;
    float a2=clamp(a*a+variance,0.0009,1.0);
    float denom=1.0-nh*nh*(1.0-a2);
    float lobe=0.25*a2/(denom*denom);
    vec3 fresnel=f0+(1.0-f0)*pow(1.0-vh,5.0);
    return fresnel*(lobe/(1.0+0.045*lobe));
}

vec3 hnLocalBlockLight(vec3 relative, vec3 normal, float level, vec3 fallback,
                       vec3 view,float roughness,vec3 f0,float seconds,out vec3 glint) {
    glint=vec3(0.0);
    vec3 receiver = relative+fract(cameraPosition);
    vec3 edge = vec3(hnOccupancyOrigin)-abs(receiver);
    float coverage = smoothstep(1.0,7.0,min(edge.x,min(edge.y,edge.z)));
    if (coverage <= 0.0) return fallback;

    vec3 binOffset = mod(floor(cameraPosition),8.0);
    vec3 binPosition = receiver+binOffset;
    ivec3 receiverBin = ivec3(floor(binPosition/8.0))+hnBinOrigin;
    vec3 localLight = vec3(0.0);
    float influence = 0.0;

    // One deterministic candidate per bin. The radius is no larger than one bin.
    for (int y=-1; y<=1; ++y) for (int z=-1; z<=1; ++z) for (int x=-1; x<=1; ++x) {
        ivec3 bin = receiverBin+ivec3(x,y,z);
        if (any(lessThan(bin,ivec3(0))) || any(greaterThanEqual(bin,hnBinSize))) continue;
        uint entry = texelFetch(hnEmitterMap,bin,0).r;
        if (entry == 0u) continue;
        vec3 cellOffset = vec3(entry&7u,(entry>>3u)&7u,(entry>>6u)&7u);
        vec3 center = vec3((bin-hnBinOrigin)*8)+cellOffset+0.5-binOffset;
        vec3 displacement = center-receiver;
        float distance2 = dot(displacement,displacement);
        if (distance2 >= 64.0) continue;
        // A bin entry and its occupancy word must describe the same source.
        // Fade at both grids' boundaries, which move on different intervals.
        vec3 margin = vec3(hnOccupancyOrigin)-max(abs(center),abs(center+binOffset));
        float sourceCoverage = smoothstep(0.5,3.5,min(margin.x,min(margin.y,margin.z)));
        if (sourceCoverage<=0.0) continue;
        ivec3 address = ivec3(floor(center))+hnOccupancyOrigin;
        uint typeCode=(entry>>9u)&3u;
        uint expected=typeCode==1u ? 5u : 4u;
        if (texelFetch(hnMap,address,0).r!=expected) continue;
        float reach = sourceCoverage*(1.0-smoothstep(36.0,64.0,distance2));
        influence = max(influence,reach);
        vec3 direction = displacement*inversesqrt(max(distance2,1e-6));
        float cosine = max(0.0,dot(normal,direction));
        if (cosine <= 0.001) continue;
        vec3 start = receiver+normal*0.006;
        float radius=typeCode==2u ? 0.072 : (typeCode==3u ? 0.14 : 0.26);
        float visibility = hnLampVisibility(start,center,radius);
        if(visibility<=0.0) continue;
        vec3 emission=typeCode==1u ? vec3(0.21,1.22,1.64) : vec3(2.28,1.07,0.405);
        if(typeCode>=2u) {
            bool candle=typeCode==2u;
            emission*=hnFlamePulse(floor(cameraPosition)+center,seconds,candle);
            if(candle) emission*=vec3(0.39,0.31,0.21);
        }
        vec3 beam=emission*(1.5*cosine*visibility*reach/(1.0+0.32*distance2));
        localLight+=beam;
        glint+=beam*hnLampHighlight(normal,view,direction,roughness,f0,radius,distance2);
    }
    // A low vanilla level often means the light took a detour around a
    // wall. Never reintroduce that scalar term behind a mapped blocker.
    // Fade only the mapped contribution into darkness at light level zero.
    float levelFade = smoothstep(0.0,3.0/15.0,level);
    glint*=coverage*levelFade;
    return fallback*(1.0-coverage*influence)+localLight*coverage*levelFade;
}

vec3 hnLocalBlockLight(vec3 relative,vec3 normal,float level,vec3 fallback) {
    vec3 unused;
    return hnLocalBlockLight(relative,normal,level,fallback,normal,1.0,vec3(0.0),0.0,unused);
}
