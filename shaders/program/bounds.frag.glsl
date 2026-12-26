#include "/lib/settings.glsl"
uniform mat4 gbufferProjectionInverse;
uniform sampler2D depthtex1;

#ifndef RG32F
const int RG32F=33328;
#endif
const int colortex11Format=RG32F;

/* RENDERTARGETS: 11 */
void main() {
    // Reduce hardware depth before conversion. Sky contributes no surface.
    // A partial tile beyond this image is always tested at full resolution.
    ivec2 base=ivec2(gl_FragCoord.xy)*4;
    ivec2 extent=textureSize(depthtex1,0);
    vec2 bounds=vec2(1.0,0.0);
    for(int y=0;y<4;++y) for(int x=0;x<4;++x) {
        ivec2 at=base+ivec2(x,y);
        if(any(greaterThanEqual(at,extent))) continue;
        float z=texelFetch(depthtex1,at,0).r;
        if(z<1.0) bounds=vec2(min(bounds.x,z),max(bounds.y,z));
    }
    vec2 w=gbufferProjectionInverse[2][3]*(2.0*bounds-1.0)+gbufferProjectionInverse[3][3];
    vec2 rangeZ=-(gbufferProjectionInverse[2][2]*(2.0*bounds-1.0)+gbufferProjectionInverse[3][2])/max(w,vec2(1e-7));
    gl_FragData[0]=vec4(bounds.x>=1.0 ? vec2(1e7,0) : rangeZ,0,1);
}
