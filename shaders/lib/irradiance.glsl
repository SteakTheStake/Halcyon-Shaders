vec3 hnGridPoint(ivec2 at,ivec2 grid,ivec2 fullSize,float depth,vec2 scale) {
    vec2 uv=hnReceiverUV(at,grid,fullSize);
    return vec3((2.0*uv-1.0)*scale,-1.0)*depth;
}

// Compare against the receiver plane before filtering. Raw depth alone
// rejects neighbors along a sloping wall and admits parallel surfaces.
bool hnSamePlane(vec3 point,vec3 normal,vec3 neighbor,float spacing) {
    vec3 gap=neighbor-point;
    return abs(dot(gap,normal))<=0.016-0.0012*point.z &&
           abs(gap.z)<spacing*(0.13-0.035*point.z);
}
