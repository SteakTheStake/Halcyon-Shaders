// Work on the original unit cube. The position of a shared point determines
// the entire deformation, independent of which triangle or face submitted it.
#ifdef HN_LOG_NEIGHBORS
#include "/lib/mesh_faces.glsl"
float hnLogClearance(uint owner,vec3 side) {
    // A fully buried neighbor contributes no vertices, just like air.
    // Use the owner's face bits so a missing underside stays at grade
    // while the bottom of an overhang can roll all the way round.
    uvec3 bits=uvec3(1u,4u,16u)<<uvec3(greaterThan(side,vec3(0.0)));
    vec3 weight=smoothstep(vec3(0.22),vec3(0.496),abs(side));
    vec3 free=mix(1.0-weight,vec3(1.0),notEqual(bits&owner,uvec3(0u)));
    return free.x*free.y*free.z;
}
#endif

vec3 hnLogShift(int id,vec3 point,vec3 local,vec3 face,out vec3 normal) {
    vec3 axis=hnTrunkAxis(id);
    float along=dot(local,axis);
    vec3 side=local-axis*along;
    float span=max(max(abs(side.x),abs(side.y)),abs(side.z));
    normal=face;
    if(span<0.20) return vec3(0);
    float reach=1.0-smoothstep(12.0,24.0,length(point));
    if(reach<=0.0) return vec3(0.0);
    float amount=reach;
    float barkWeight=1.0;
    vec3 flare=vec3(0.0);
    #ifdef HN_LOG_NEIGHBORS
        ivec3 cell=ivec3(floor(point+fract(cameraPosition)-local))+hnSoilOrigin;
        float coverage=hnSoilFade(cell,point);
        if(coverage<=0.0) return vec3(0);
        uint owner=texelFetch(hnSoilMap,cell,0).r;
        if(int(owner>>24u)!=id) return vec3(0);
        amount*=coverage*hnLogClearance(owner,side);
        if(hnUprightBark(id)) flare=reach*hnRootOffset(point,-local);
        if(abs(along)>0.29) {
            // Share the clearance of both blocks at a joint. A buried end
            // must cover the missing support face at the soil surface.
            ivec3 next=cell+ivec3(axis*sign(along));
            uint adjacent=texelFetch(hnSoilMap,next,0).r;
            int neighbor=int(adjacent>>24u);
            float join=smoothstep(0.29,0.495,abs(along));
            if(hnTimberBlock(neighbor) && (adjacent&64u)==0u && dot(hnTrunkAxis(neighbor),axis)>0.99) {
                float other=hnLogClearance(adjacent,side);
                amount*=mix(1.0,other,join);
                if(!hnBark(neighbor)) barkWeight=1.0-join;
            } else if(along>0.0 || dot(flare,flare)==0.0) {
                uint cap=hnMeshFace(axis*sign(along));
                if(neighbor!=0 || (owner&cap)==0u) amount*=1.0-join;
            }
        }
    #endif
    // Cut a circular fillet around each corner while retaining broad flats.
    vec3 d=side/max(span,0.001);
    vec3 flatPart=clamp(0.5*d,vec3(-0.20),vec3(0.20));
    vec3 outward=normalize(0.5*d-flatPart);
    vec3 curve=flatPart+0.30*outward;
    float rim=smoothstep(0.22,0.5,span);
    vec3 delta=(curve-0.5*d)*rim;
    if(hnBark(id)) {
        // The two coordinates wrap around the post in world space. Ridges
        // survive across end-to-end joins and meet the cap at the same depth.
        vec3 p=hnDepthWorld(point);
        vec2 section=axis.y>0.5 ? p.xz : (axis.x>0.5 ? p.zy : p.xy);
        float y=dot(p,axis);
        float run=dot(section,vec2(1.0,1.13));
        float warp=hnNoise(vec2(run*2.69,y*0.86));
        float plate=hnNoise(vec2(run*6.47+1.06*warp,y*1.52));
        float split=smoothstep(0.0,0.115,abs(plate-0.48));
        float ridge=0.026*(plate-0.34)+0.024*split-0.014;
        delta+=outward*barkWeight*ridge*smoothstep(0.385,0.50,span);
    }
    if(abs(dot(axis,face))<0.5) {
        vec3 rise=vec3(0.0,1.0,0.0)*min(0.82,length(flare.xz)*3.8);
        normal=normalize(mix(face,outward,amount)+rise);
    }
    return amount*delta+flare;
}
