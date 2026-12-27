// Normal-only rounding for exposed cubic edges. The caster stores either
// a terrain ID or the solid sentinel 1. Both seal a shared block boundary.
float hnDressRadius(int id) {
    if(id==135 || id==136 || id==159) return 0.043; // turf and loose soil
    if(id==111 || id==156 || id==157 || id==164) return 0.034;
    if(id==153 || id==161 || id==114) return 0.029; // fabric, straw, snow
    if(id==151 || id==158 || id==160) return 0.009; // hard polished edges
    if(id==128 || id==162 || id==168) return 0.013;
    if(id==152 || id==155 || (id>=165 && id<=169)) return 0.016;
    if(id==150 || id==163) return 0.021;
    return 0.024;
}

void hnDressEdges(int id,vec3 relative,vec3 face,float pixel,inout vec3 n) {
    if(hnTimberBlock(id) || !hnGroundMaterial(id)) return;
    float radius=hnDressRadius(id);
    if(pixel>=2.0*radius) return;
    vec3 point=relative+fract(cameraPosition);
    // Recover the owner on either side of the origin using the undeformed
    // position. Only axis-aligned full block faces have a conventional rim.
    vec3 owner=floor(point-0.08*face);
    vec3 local=point-owner-0.5;
    if(abs(dot(local,face)-0.5)>0.003) return;
    vec3 distanceIn=vec3(0.5)-abs(local)+abs(face);
    float width=radius+min(0.5*pixel,0.5*radius);
    if(min(distanceIn.x,min(distanceIn.y,distanceIn.z))>=width) return;

    ivec3 cell=ivec3(owner)+hnSoilOrigin;
    // hnSoilFade checks the volume bounds with a two-cell apron before
    // any fetch. A missing owner is not evidence of open air around it.
    float fade=hnSoilFade(cell,relative)*(1.0-smoothstep(0.58,2.0,pixel/radius));
    if(fade<=0.0) return;
    if(hnSoilID(cell)==0) return;
    vec3 roll=vec3(0.0);
    for(int i=0;i<3;++i) {
        if(distanceIn[i]>=width) continue;
        ivec3 stepCell=ivec3(0);
        stepCell[i]=int(sign(local[i]));
        if(hnSoilID(cell+stepCell)!=0) continue;
        roll[i]=float(stepCell[i])*fade*(1.0-smoothstep(0.0,width,distanceIn[i]));
    }
    float weight=max(abs(roll.x),max(abs(roll.y),abs(roll.z)));
    if(weight<=0.0) return;
    // A corner with two open sides approaches the common body diagonal.
    // Attenuate only the tangent detail at the rim. Leave pigment, material
    // channels and the real vertex positions completely unchanged.
    n=normalize(mix(n,face,0.84*weight)+roll);
}
