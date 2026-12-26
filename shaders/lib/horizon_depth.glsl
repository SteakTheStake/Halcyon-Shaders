// DH and the vanilla renderer have different clipping planes. Only
// compare positions after unprojection to the same view coordinates.
uniform mat4 dhProjectionInverse;
bool hnDistantNearer(vec2 uv,float z,float lodZ,out vec3 lodView) {
    vec2 ndc=2.0*uv-1.0;
    vec4 lod=dhProjectionInverse*vec4(ndc,2.0*lodZ-1.0,1.0);
    lodView=lod.xyz/max(lod.w,1e-7);
    vec4 nearPoint=gbufferProjectionInverse*vec4(ndc,2.0*z-1.0,1.0);
    return lodZ<1.0 && lod.w>0.0 && (z>=1.0 || lodView.z*nearPoint.w>nearPoint.z+0.01*nearPoint.w);
}
