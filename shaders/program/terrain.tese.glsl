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
    #if HN_GROUND_EDGES == 1
        #define HN_LOG_NEIGHBORS
        #define HN_GROUND_VERTEX
        #include "/lib/ground_edges.glsl"
        #include "/lib/log_geometry.glsl"
        bool hnWallFace(ivec3 cell,int id,uint bit) {
            uint info=texelFetch(hnSoilMap,cell,0).r;
            return int(info>>24u)==id && (info&bit)!=0u;
        }

        // A stacked pair must use the same mortared bed along its seam.
        // A corner needs *all four* matching faces, including the diagonal.
        // Step backs and missing shadow data therefore keep a sealed rim.
        float hnWallSeal(vec3 center,vec3 point,vec3 face,int id) {
            vec3 local=point+fract(cameraPosition)-center;
            ivec3 u=abs(face.x)>0.7 ? ivec3(0,0,1) : ivec3(1,0,0);
            ivec3 v=abs(face.y)>0.7 ? ivec3(0,0,1) : ivec3(0,1,0);
            vec2 q=vec2(dot(local,vec3(u)),dot(local,vec3(v)));
            vec2 rim=smoothstep(vec2(0.455),vec2(0.498),abs(q));
            if(max(rim.x,rim.y)==0.0) return 1.0;
            ivec3 cell=ivec3(floor(center))+hnSoilOrigin;
            float sealed=1.0-max(rim.x,rim.y);
            if(hnSoilFade(cell,point)<=0.0) return sealed;
            uint bit=hnMeshFace(face);
            if(!hnWallFace(cell,id,bit)) return sealed;
            u*=int(sign(q.x));
            v*=int(sign(q.y));
            bool across=rim.x>0.0 && hnWallFace(cell+u,id,bit);
            bool above=rim.y>0.0 && hnWallFace(cell+v,id,bit);
            float open=(across ? rim.x : 0.0)*(1.0-rim.y)
                      +(above ? rim.y : 0.0)*(1.0-rim.x);
            if(across && above && hnWallFace(cell+u+v,id,bit)) open+=rim.x*rim.y;
            return (1.0-rim.x)*(1.0-rim.y)+open;
        }
    #endif
    uniform mat4 gbufferModelView, gbufferProjection;
    uniform sampler2D gtexture;
    #if HN_LABPBR == 1
        uniform sampler2D normals, specular;
        #include "/lib/lab_flags.glsl"
    #endif
    // Redistribute samples toward the thin mortar without adding triangles.
    // The two legs of a unit face use a monotone, reflection-symmetric
    // warp. Its restriction on the diagonal is identical in both triangles.
    vec3 hnCourseWeights(vec3 w,int id) {
        vec3 ab=tcPoint[1]-tcPoint[0],ac=tcPoint[2]-tcPoint[0];
        int right=dot(ab,ab)>1.5 ? 2 : (dot(ac,ac)>1.5 ? 1 : 0);
        int i=(right+1)%3, j=(right+2)%3;
        float rate=(id==168 || id==128) ? 25.13274123 : 12.56637061;
        vec2 legs=vec2(w[i],w[j]);
        vec2 curve=clamp(legs-(0.58/rate)*sin(rate*legs),0.0,1.0);
        w[i]=curve.x;
        w[j]=curve.y;
        w[right]=max(0.0,1.0-curve.x-curve.y);
        return w;
    }
#endif
#define HN_BARY(a) (weights.x*a[0]+weights.y*a[1]+weights.z*a[2])
void main() {
    vec3 weights=gl_TessCoord;
    #if HN_DEPTH_MODE == 2 && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
        if(gl_TessLevelInner[0]>1.0 && (hnMasonry(tcMaterial[0]) || tcMaterial[0]==128))
            weights=hnCourseWeights(weights,tcMaterial[0]);
    #endif
    gl_Position=weights.x*gl_in[0].gl_Position+weights.y*gl_in[1].gl_Position+weights.z*gl_in[2].gl_Position;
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
        if(gl_TessLevelInner[0]<=1.0) return;
        bool nativeTile=true;
        #if HN_LABPBR == 1
            // A neutral texel inside an authored face is still part of that
            // material. Keep the whole face flat there instead of replacing
            // a height of 1 with a procedural lump.
            vec2 texels=vec2(textureSize(gtexture,0));
            nativeTile=hnGroundMaterial(material) && 2.0*atlasHalfTile.x*texels.x<=16.55 &&
                       hnLabNeutralAt(normals,specular,atlasMidpoint);
        #endif
        #ifdef HN_LOG_NEIGHBORS
            // Opposite corners define the unit face independently of
            // tessellation order, including at half-block translations.
            vec3 lo=min(tcPoint[0],min(tcPoint[1],tcPoint[2]));
            vec3 hi=max(tcPoint[0],max(tcPoint[1],tcPoint[2]));
            vec3 center=0.5*(lo+hi-faceNormal)+fract(cameraPosition);
            #if HN_LABPBR == 1
                if(hnTimberBlock(material) && nativeTile) {
                    ivec3 owner=ivec3(floor(center))+hnSoilOrigin;
                    if(hnSoilFade(owner,relativePos)>0.0 && (texelFetch(hnSoilMap,owner,0).r&64u)!=0u)
                        nativeTile=false;
                }
            #endif
            #if HN_VEGETATION > 0
                if(nativeTile && material==135 && faceNormal.y>0.99) meshNormal=faceNormal;
            #endif
            if(hnTimberBlock(material) && nativeTile) {
                // Cap and sides must share precisely the same deformation.
                vec3 local=relativePos+fract(cameraPosition)-center;
                meshOffset=hnLogShift(material,relativePos,local,faceNormal,meshNormal);
                relativePos+=meshOffset;
                gl_Position+=gbufferProjection*gbufferModelView*vec4(meshOffset,0.0);
                return;
            }
        #endif
        float amount=hnDepthFade(relativePos,atlas,atlasMidpoint,atlasHalfTile);
        #ifdef HN_LOG_NEIGHBORS
            if(hnCrafted(material) && nativeTile) {
                amount=hnWallSeal(center,relativePos,faceNormal,material)*hnReliefRange(relativePos);
            }
        #endif
        if(amount>0.0) {
            float h=0.0;
            #if HN_LABPBR == 1
                vec2 inset=max(atlasHalfTile-0.5/texels,vec2(0.0));
                vec2 inside=clamp(atlas,atlasMidpoint-inset,atlasMidpoint+inset);
                inside=hnStyleTexel(inside,atlasMidpoint,atlasHalfTile,texels);
                vec4 mapped=textureLod(normals,inside,0.0);
                if(hnLabNormal(mapped)) h=mapped.a-1.0;
                else if(nativeTile && !hnLabSpec(textureLod(specular,inside,0.0)))
            #endif
            {
                vec3 p=hnDepthWorld(relativePos);
                h=hnSurfaceHeight(material,hnDepthPlane(material,p,faceNormal))-0.5;
            }
            meshOffset=faceNormal*(h*amount*hnDepthScale(material));
            relativePos+=meshOffset;
            gl_Position+=gbufferProjection*gbufferModelView*vec4(meshOffset,0.0);
        }
    #endif
}
