#include "/lib/settings.glsl"
layout(triangles,equal_spacing,ccw) in;
in vec2 tcAtlas[], tcLight[];
in vec3 tcPoint[], tcNormal[];
in vec4 tcTint[];
flat in int tcMaterial[];
out vec2 atlas, illumination;
out vec3 relativePos, faceNormal;
out vec4 tint;
flat out int material;
#if HN_DEPTH_MODE == 2
    out vec3 meshOffset;
    out vec3 meshNormal;
#endif
#if HN_LABPBR == 1 || (HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0)
    flat in vec2 tcMid[], tcHalf[];
    flat out vec2 atlasMidpoint, atlasHalfTile;
#endif
#if HN_VEGETATION > 0
    in vec3 tcPlant[];
    out vec3 plantLocal;
#endif
#if HN_DEPTH_MODE == 2 && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
    uniform vec3 cameraPosition;
    #include "/lib/math.glsl"
    #include "/lib/height.glsl"
    #if HN_LABPBR == 0 && HN_GROUND_EDGES == 1
        #define HN_LOG_NEIGHBORS
        #define HN_GROUND_VERTEX
        #include "/lib/ground_edges.glsl"
        #include "/lib/log_geometry.glsl"
    #endif
    uniform mat4 gbufferModelView, gbufferProjection;
    uniform sampler2D gtexture;
    #if HN_LABPBR == 1
        uniform sampler2D normals, specular;
    #endif
#endif
#define HN_BARY(a) (gl_TessCoord.x*a[0]+gl_TessCoord.y*a[1]+gl_TessCoord.z*a[2])
void main() {
    gl_Position=gl_TessCoord.x*gl_in[0].gl_Position+gl_TessCoord.y*gl_in[1].gl_Position+gl_TessCoord.z*gl_in[2].gl_Position;
    relativePos=HN_BARY(tcPoint);
    faceNormal=HN_BARY(tcNormal);
    tint=HN_BARY(tcTint);
    illumination=HN_BARY(tcLight);
    atlas=HN_BARY(tcAtlas);
    material=tcMaterial[0];
    #if HN_DEPTH_MODE == 2
        meshOffset=vec3(0);
        meshNormal=vec3(0);
    #endif
    #if HN_LABPBR == 1 || (HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0)
        atlasMidpoint=tcMid[0];
        atlasHalfTile=tcHalf[0];
    #endif
    #if HN_VEGETATION > 0
        plantLocal=HN_BARY(tcPlant);
    #endif
    #if HN_DEPTH_MODE == 2 && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
        #ifdef HN_LOG_NEIGHBORS
            if(hnTimberBlock(material) && gl_TessLevelInner[0]>1.0) {
                // Recover the block from its triangle interior. The end cap
                // and each side must share precisely the same 3D deformation.
                vec3 center=floor((tcPoint[0]+tcPoint[1]+tcPoint[2])/3.0+fract(cameraPosition)
                                  -0.15*faceNormal)+0.5;
                vec3 local=relativePos+fract(cameraPosition)-center;
                meshOffset=hnLogShift(material,relativePos,local,faceNormal,meshNormal);
                relativePos+=meshOffset;
                gl_Position+=gbufferProjection*gbufferModelView*vec4(meshOffset,0.0);
                return;
            }
        #endif
        float amount=hnDepthFade(relativePos,atlas,atlasMidpoint,atlasHalfTile);
        if(gl_TessLevelInner[0]>1.0 && amount>0.0) {
            vec3 p=hnDepthWorld(relativePos);
            float h=hnSurfaceHeight(material,hnDepthPlane(material,p,faceNormal))-0.5;
            #if HN_LABPBR == 1
                vec4 mapped=textureLod(normals,atlas,0.0);
                vec4 spec=textureLod(specular,atlas,0.0);
                bool normalMap=any(notEqual(mapped.rgb,vec3(0.0))) &&
                    (mapped.a<0.998 || mapped.b<0.998 || any(greaterThan(abs(mapped.rg-0.5),vec2(0.002))));
                bool coated=any(greaterThan(spec.rgb,vec3(0.0))) || (spec.a>0.0 && spec.a<0.998);
                if(normalMap) h=mapped.a-1.0;
                else if(coated || 2.0*atlasHalfTile.x*float(textureSize(gtexture,0).x)>16.55)
                    h=0.0;
            #endif
            meshOffset=faceNormal*(h*amount*hnDepthScale(material));
            relativePos+=meshOffset;
            gl_Position+=gbufferProjection*gbufferModelView*vec4(meshOffset,0.0);
        }
    #endif
}
