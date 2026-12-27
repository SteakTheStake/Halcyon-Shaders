#include "/lib/settings.glsl"
layout(vertices=3) out;
uniform sampler2D gtexture;
in vec2 atlas[], illumination[];
in vec3 relativePos[], faceNormal[];
in vec4 tint[];
flat in int material[];
out vec2 tcAtlas[], tcLight[];
out vec3 tcPoint[], tcNormal[];
out vec4 tcTint[];
flat out int tcMaterial[];
#if HN_LABPBR == 1 || (HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0)
    flat in vec2 atlasMidpoint[], atlasHalfTile[];
    flat out vec2 tcMid[], tcHalf[];
#endif
#if HN_VEGETATION > 0
    in vec3 plantLocal[];
    out vec3 tcPlant[];
#endif
// Use the same edge metric on both triangles, including the shared diagonal.
float hnDivisions(vec3 a,vec3 b) {
    float dist=length((a+b)*0.5);
    #if HN_LABPBR == 0 && HN_GROUND_EDGES == 1
        if(hnTimberBlock(material[0]))
            return dist<3.5 ? 20.0 : (dist<6.5 ? 12.0 : (dist<11.0 ? 8.0 : (dist<16.5 ? 4.0 : 1.0)));
    #endif
    if(material[0]>=165 && material[0]<=169 && dist<6.5) return dist<3.5 ? 16.0 : 10.0;
    return dist<3.5 ? 8.0 : (dist<6.5 ? 4.0 : (dist<10.5 ? 2.0 : 1.0));
}
void main() {
    gl_out[gl_InvocationID].gl_Position=gl_in[gl_InvocationID].gl_Position;
    tcPoint[gl_InvocationID]=relativePos[gl_InvocationID];
    tcNormal[gl_InvocationID]=faceNormal[gl_InvocationID];
    tcAtlas[gl_InvocationID]=atlas[gl_InvocationID];
    tcLight[gl_InvocationID]=illumination[gl_InvocationID];
    tcTint[gl_InvocationID]=tint[gl_InvocationID];
    tcMaterial[gl_InvocationID]=material[gl_InvocationID];
    #if HN_LABPBR == 1 || (HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0)
        tcMid[gl_InvocationID]=atlasMidpoint[gl_InvocationID];
        tcHalf[gl_InvocationID]=atlasHalfTile[gl_InvocationID];
    #endif
    #if HN_VEGETATION > 0
        tcPlant[gl_InvocationID]=plantLocal[gl_InvocationID];
    #endif
    if(gl_InvocationID==0) {
        vec3 levels=vec3(1.0);
        #if HN_DEPTH_MODE == 2 && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
            vec2 extent=2.0*atlasHalfTile[0]*vec2(textureSize(gtexture,0));
            bool full=all(lessThan(abs(extent-16.0),vec2(0.55)));
            #if HN_LABPBR == 1
                full=full || (extent.x>=31.5 && abs(extent.x-extent.y)<0.55);
            #endif
            vec3 axial=abs(faceNormal[0]);
            if(full && hnGroundMaterial(material[0]) && max(max(axial.x,axial.y),axial.z)>0.999) {
                levels.x=hnDivisions(relativePos[1],relativePos[2]);
                levels.y=hnDivisions(relativePos[2],relativePos[0]);
                levels.z=hnDivisions(relativePos[0],relativePos[1]);
            }
        #endif
        gl_TessLevelOuter[0]=levels.x;
        gl_TessLevelOuter[1]=levels.y;
        gl_TessLevelOuter[2]=levels.z;
        gl_TessLevelInner[0]=max(max(levels.x,levels.y),levels.z);
    }
}
