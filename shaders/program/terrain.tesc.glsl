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
#if HN_LABPBR == 1
uniform vec3 cameraPosition;
uniform sampler2D normals;
// A square sprite alone can also describe a recessed panel, plant card
// or scaled model. Require three grid corners and a unit axial face.
bool hnMappedCube(vec3 axial) {
    vec3 a=relativePos[0]+fract(cameraPosition);
    vec3 b=relativePos[1]+fract(cameraPosition);
    vec3 c=relativePos[2]+fract(cameraPosition);
    vec3 span=max(a,max(b,c))-min(a,min(b,c));
    vec3 error=max(abs(a-round(a)),max(abs(b-round(b)),abs(c-round(c))));
    return all(lessThan(error,vec3(0.004))) &&
           all(lessThan(abs(span+axial-1.0),vec3(0.005))) &&
           abs(dot(cross(b-a,c-a),faceNormal[0]))>0.99;
}
#endif
// Use the same edge metric on both triangles, including the shared diagonal.
float hnDivisions(vec3 a,vec3 b) {
    float dist=length((a+b)*0.5);
    #if HN_GROUND_EDGES == 1
        // The shared rim must still have midpoints when the log fades out
        // at 24 blocks. The outer tier keeps four segments per curved edge.
        if(hnTimberBlock(material[0])) {
            if(dist<8.5) return 20.0;
            if(dist<14.5) return 10.0;
            return dist<25.0 ? 4.0 : 1.0;
        }
        #if HN_VEGETATION > 0
            if(material[0]==135 && faceNormal[0].y>0.99 && dist<10.5)
                return dist<6.5 ? 8.0 : 4.0;
        #endif
    #endif
    if(hnCrafted(material[0])) {
        // Four courses per block and uneven stone need extra rows nearby.
        bool dense=material[0]==168 || material[0]==128 || hnCobble(material[0]);
        #if HN_SURFACE_DETAIL >= 2
            if(dist<2.6) return dense ? 28.0 : 24.0;
            if(dist<4.5) return dense ? 20.0 : 16.0;
        #else
            if(dist<2.6) return dense ? 24.0 : 20.0;
            if(dist<4.5) return dense ? 16.0 : 14.0;
        #endif
        if(dist<6.5) return dense ? 12.0 : 10.0;
        if(dist<8.5) return dense ? 8.0 : 6.0;
        if(dist<13.5) return 4.0;
    }
    return dist<2.5 ? 12.0 : (dist<4.0 ? 8.0 : (dist<7.0 ? 4.0 : (dist<18.0 ? 2.0 : 1.0)));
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
            vec3 axial=abs(faceNormal[0]);
            bool eligible=hnGroundMaterial(material[0]);
            #if HN_LABPBR == 1
                full=min(extent.x,extent.y)>=15.5 && abs(extent.x-extent.y)<0.55;
                // Avoid sampling a single center texel as proof of height.
                // Engravings can be confined to just the edge of the tile.
                if(full && !eligible && !hnFoliage(material[0]) && textureSize(normals,0).x>=16)
                    eligible=hnMappedCube(axial);
            #endif
            if(full && eligible && max(max(axial.x,axial.y),axial.z)>0.999) {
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
