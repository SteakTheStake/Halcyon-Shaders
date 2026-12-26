#include "/lib/swell.glsl"
uniform usampler3D hnMap;

float hnWetCorner(vec3 relative) {
    vec3 local=relative+fract(cameraPosition);
    // Shared corners must agree from every quad, including negative chunks.
    // Only a free surface at source height can move. Pin bottoms and slopes.
    if (abs(fract(local.y)-0.8889)>0.018) return 0.0;
    float weight=(1.0-smoothstep(21.0,30.0,length(relative.xz)))
                *(1.0-smoothstep(10.0,13.0,abs(relative.y)));
    if (weight<=0.0) return 0.0;
    vec2 corner=floor(local.xz+0.5);
    if (any(greaterThan(abs(local.xz-corner),vec2(0.006)))) return 0.0;
    ivec3 cell=ivec3(corner.x,floor(local.y),corner.y)+ivec3(32,16,32);
    if (any(lessThan(cell,ivec3(1,2,1))) ||
        any(greaterThanEqual(cell,textureSize(hnMap,0)-ivec3(0,2,0)))) return 0.0;
    for (int i=0;i<4;++i) {
        ivec3 p=cell-ivec3(i%2,0,i/2);
        uint surface=texelFetch(hnMap,p,0).r;
        if (surface<184u || surface>185u) return 0.0;
        if (texelFetch(hnMap,p+ivec3(0,1,0),0).r!=0u) return 0.0;
        // Reject vertically adjacent basins separated by a single block.
        // A fully submerged cell at depth two belongs to the same column.
        uint below=texelFetch(hnMap,p-ivec3(0,2,0),0).r;
        if (below>=128u && below<192u) return 0.0;
        if (texelFetch(hnMap,p+ivec3(0,2,0),0).r!=0u) return 0.0;
        uint bed=texelFetch(hnMap,p-ivec3(0,1,0),0).r;
        if(bed>0u && bed<128u) weight=min(weight,0.13);
    }
    return weight;
}

// Only solid neighbors make surf. A missing face or a clipmap boundary
// must never produce a white outline that follows the player.
float hnShoreCorner(vec3 relative) {
    vec3 local=relative+fract(cameraPosition);
    float range=1.0-smoothstep(20.0,28.0,length(relative.xz));
    if(range<=0.0 || abs(relative.y)>=13.0 || abs(fract(local.y)-0.8889)>0.018) return 0.0;
    ivec3 at=ivec3(floor(local+vec3(0.5,0.0,0.5)))+ivec3(32,16,32);
    float coast=0.0;
    for(int i=0;i<4;i++) {
        ivec3 side=ivec3(i%2,0,i/2);
        uint next=texelFetch(hnMap,at-side,0).r;
        uint outer=texelFetch(hnMap,at+ivec3(1,0,1)-3*side,0).r;
        if(next==3u || next==6u) coast=1.0;
        if(outer==3u || outer==6u) coast=max(coast,0.55);
    }
    return coast*range*(1.0-smoothstep(10.0,13.0,abs(relative.y)));
}

vec3 hnWaterOffset(vec3 relative, float time, float weather, out vec2 slope, out float weight) {
    vec3 local=relative+fract(cameraPosition);
    vec2 xz=floor(local.xz+0.5);
    if(all(lessThan(abs(local.xz-xz),vec2(0.006))))
        relative.xz=xz-fract(cameraPosition.xz);
    weight=hnWetCorner(relative)*hnSwellExposure(cameraPosition.y+relative.y);
    // The game chooses the eye medium from the undisplaced liquid level.
    // Keep the first few vertices under a swimmer close to that level.
    float surfaceEye=1.0-smoothstep(0.12,1.55,abs(relative.y));
    weight*=mix(1.0,smoothstep(0.6,3.6,length(relative.xz)),surfaceEye);
    slope=vec2(0.0);
    if (weight<=0.0) return vec3(0.0);
    vec2 corner=floor(cameraPosition.xz)+floor(relative.xz+fract(cameraPosition.xz)+0.5);
    return hnMeshDisplacement(corner,time,weather,weight,slope);
}

vec3 hnWaterOffset(vec3 relative, float time, float weather, out vec2 slope) {
    float weight;
    return hnWaterOffset(relative,time,weather,slope,weight);
}
