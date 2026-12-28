#include "/lib/settings.glsl"
#include "/lib/environment.glsl"
#include "/lib/shadow.glsl"
#include "/lib/light.glsl"
#if defined HN_TERRAIN && defined HN_OVERWORLD && HN_TERRAIN_AIR == 1 && HN_DIAGNOSTIC == 0
    #include "/lib/uplands.glsl"
#endif
#if defined HN_OVERWORLD && defined HN_TERRAIN && HN_CAVERNS == 1 && HN_DIAGNOSTIC == 0
    #include "/lib/cave.glsl"
#endif
#if defined HN_TERRAIN || defined HN_TRANSLUCENT
    #include "/lib/lava.glsl"
    #if defined HN_NETHER && defined HN_TERRAIN && HN_THERMAL > 0 && HN_DIAGNOSTIC == 0
        #include "/lib/heat.glsl"
    #endif
#endif
#ifdef HN_TRANSLUCENT
    uniform sampler2D colortex4;
    uniform sampler2D depthtex1;
    #ifdef HN_OVERWORLD
        #include "/lib/reflection.glsl"
        #include "/lib/local_reflection.glsl"
        #include "/lib/water.glsl"
    #endif
    #include "/lib/ice.glsl"
#endif
#ifdef HN_ENTITY
    uniform vec4 entityColor;
#endif
#if defined HN_SPRITE && defined HN_OVERWORLD && HN_SPLASH_LIGHT == 1
    #include "/lib/splash.glsl"
#endif
uniform sampler2D gtexture;
#if defined HN_TERRAIN && HN_NATURAL_RELIEF == 1
    #include "/lib/relief.glsl"
    #if HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
        #include "/lib/surface.glsl"
        #include "/lib/height.glsl"
        #include "/lib/generated.glsl"
        #include "/lib/crafted.glsl"
        #if HN_GROUND_EDGES == 1 && defined HN_OVERWORLD
            #include "/lib/ground_edges.glsl"
            #include "/lib/edge_finish.glsl"
        #endif
        #if defined HN_OVERWORLD && HN_VEGETATION > 0
            #include "/lib/botanical.glsl"
            #include "/lib/sprigs.glsl"
            #include "/lib/flowers.glsl"
            #define HN_FLOWER_HEADS
        #endif
    #endif
    #if defined HN_OVERWORLD && HN_PATINA > 0
        #include "/lib/patina.glsl"
    #endif
#endif
#if HN_LABPBR == 1 && (defined HN_TERRAIN || defined HN_BLOCK || defined HN_ENTITY || defined HN_HAND || defined HN_TRANSLUCENT)
    #define HN_LAB_READER
    #include "/lib/labpbr.glsl"
#endif
#if defined HN_TERRAIN && (HN_LABPBR == 1 || (HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0))
    flat in vec2 atlasMidpoint;
    flat in vec2 atlasHalfTile;
#endif
#if defined HN_OVERWORLD && HN_CONTACT_SHADOWS == 1
    #ifndef RGBA16F
        const int RGBA16F=34842;
        #define HN_RGBA16F_DECLARED
    #endif
    const int colortex6Format=RGBA16F;
    const vec4 colortex6ClearColor=vec4(0.0,0.0,0.0,0.0);
#endif
#if defined HN_OVERWORLD && HN_MATERIAL_REFLECTIONS == 1
    #if !defined RGBA16F && !defined HN_RGBA16F_DECLARED
        const int RGBA16F=34842;
    #endif
    const int colortex8Format=RGBA16F;
    const vec4 colortex8ClearColor=vec4(0.0,0.0,0.0,0.0);
    const vec4 colortex9ClearColor=vec4(0.0,0.0,0.0,0.0);
#endif
in vec2 atlas;
in vec2 illumination;
in vec4 tint;
in vec3 relativePos;
in vec3 faceNormal;
flat in int material;
#if defined HN_OVERWORLD && defined HN_TERRAIN && HN_DEPTH_MODE == 2
    in vec3 meshOffset;
    in vec3 meshNormal;
#endif
#if defined HN_OVERWORLD && defined HN_TERRAIN && HN_VEGETATION > 0
    in vec3 plantLocal;
    #include "/lib/flora.glsl"
#endif
#if defined HN_OVERWORLD && defined HN_TRANSLUCENT && HN_WAVE_MESH > 0
in vec4 waveSlope;
in vec3 originalWaterPos;
#endif

#if defined HN_OVERWORLD && defined HN_TRANSLUCENT && HN_WAVE_MESH > 0 && HN_SPINDRIFT == 1 && HN_DIAGNOSTIC == 0
/* RENDERTARGETS: 0,5 */
#elif defined HN_TRANSLUCENT || defined HN_SPRITE
/* RENDERTARGETS: 0 */
#else
    #if defined HN_OVERWORLD && HN_MATERIAL_REFLECTIONS == 1
        #if HN_CONTACT_SHADOWS == 1
/* RENDERTARGETS: 0,5,8,9,6 */
        #else
/* RENDERTARGETS: 0,5,8,9 */
        #endif
    #elif defined HN_OVERWORLD && HN_CONTACT_SHADOWS == 1
/* RENDERTARGETS: 0,5,6 */
    #else
/* RENDERTARGETS: 0,5 */
    #endif
#endif
void main() {
    #if defined HN_TRANSLUCENT && defined HN_OVERWORLD && HN_CURRENT > 0
        #if HN_WAVE_MESH > 0
            vec2 currentSlope=hnSurfaceCurrent(originalWaterPos);
        #else
            vec2 currentSlope=hnSurfaceCurrent(relativePos);
        #endif
    #else
        vec2 currentSlope=vec2(0.0);
    #endif
    vec2 materialUV=atlas;
    // Root and grass triangles carry their pigment directly.
    #ifdef HN_TERRAIN
        bool grown=material==190 || material==191 || material==197;
    #else
        const bool grown=false;
    #endif
    vec3 n=dot(faceNormal,faceNormal)>0.0001 ? normalize(faceNormal) : vec3(0,1,0);
    vec3 geometryNormal=n;
    #if defined HN_TERRAIN || defined HN_TRANSLUCENT
        vec3 dpdx=dFdx(relativePos),dpdy=dFdy(relativePos);
        float materialFootprint=max(length(dpdx),length(dpdy));
        vec3 moltenRadiance=vec3(0.0);
    #endif
    vec4 optical=vec4(-1.0);
    vec4 surfaceMaterial=vec4(0.0);
    vec3 keyOnly=vec3(0.0);
    bool authored=false;
    #ifdef HN_LAB_READER
        vec2 uvDX=dFdx(atlas),uvDY=dFdy(atlas);
        mat3 frame=hnSurfaceFrame(n,relativePos,atlas);
        #if defined HN_TERRAIN && HN_DEPTH_MODE == 1
            vec3 eye=transpose(frame)*(-relativePos*inversesqrt(max(1e-6,dot(relativePos,relativePos))));
            if(!grown) materialUV=hnRelief(atlas,atlasMidpoint,atlasHalfTile,eye,uvDX,uvDY);
        #endif
    #endif
    #if defined HN_TERRAIN && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0 && HN_DEPTH_MODE == 1
        vec2 pigmentDX=dFdx(atlas),pigmentDY=dFdy(atlas);
    #endif
    #ifdef HN_BASIC
        vec4 texel=vec4(1.0);
    #else
        #if defined HN_TERRAIN && HN_LABPBR == 1
            if(!grown && !hnFoliage(material))
                materialUV=hnStyleTexel(materialUV,atlasMidpoint,atlasHalfTile,vec2(textureSize(gtexture,0)));
            vec4 texel=textureGrad(gtexture,materialUV,uvDX,uvDY);
        #else
            vec4 texel=texture(gtexture,atlas);
        #endif
    #endif
    #if defined HN_OVERWORLD && defined HN_TERRAIN && HN_SURFACE_DETAIL > 0 && HN_NATURAL_RELIEF == 1 && HN_DIAGNOSTIC == 0 && HN_VEGETATION > 0
        bool nativePlant=hnFoliage(material);
        #ifdef HN_LAB_READER
            // Test at one coordinate for the entire cutout, matching its caster.
            if(nativePlant)
                nativePlant=hnLabNeutralAt(normals,specular,atlasMidpoint);
        #endif
        if(nativePlant) {
            texel=hnBotanical(material,atlas,atlasMidpoint,atlasHalfTile,relativePos,texel);
            texel=hnSprig(material,atlas,atlasMidpoint,atlasHalfTile,relativePos,plantLocal,texel);
            if(hnFlower(material))
                texel=hnFlowerHead(material,atlas,atlasMidpoint,atlasHalfTile,relativePos,normalize(-relativePos),texel,n);
        }
    #endif
    if(grown) texel=vec4(1.0);
    float alpha=texel.a;
    float ao=1.0;
    #if defined HN_TERRAIN || defined HN_TRANSLUCENT
        ao=tint.a;
    #else
        alpha*=tint.a;
    #endif
    if(alpha<0.005) discard;
    vec3 base=hnLinear(texel.rgb*tint.rgb);
    #ifdef HN_ENTITY
        base=mix(base,hnLinear(entityColor.rgb),entityColor.a);
    #endif
    #if HN_DIAGNOSTIC == 1 && (defined HN_TERRAIN || defined HN_ENTITY || defined HN_BLOCK)
        if (!hnGlowing(material) && !hnMetal(material) && material!=103) base=vec3(0.58);
    #endif
    #ifdef HN_LAB_READER
        // Water and clear ice have their own optical model. Other layers
        // can use a mapped normal without a terrain atlas midpoint.
        if(!grown && material!=101 && material!=103 && material!=109)
            authored=hnLabMaterial(materialUV,uvDX,uvDY,base,frame,n,ao,optical,surfaceMaterial);
        #ifdef HN_TERRAIN
            // The face midpoint shields flat texels on an otherwise mapped
            // sprite, matching the decision in tessellation.
            if(!authored && hnGroundMaterial(material))
                authored=!hnLabNeutralAt(normals,specular,atlasMidpoint);
            #ifdef HN_FLOWER_HEADS
                if(hnFoliage(material) && !nativePlant) authored=true;
            #endif
        #endif
    #endif
    #if defined HN_TERRAIN && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
        bool nativeSurface=!authored && alpha>0.99 && hnGroundMaterial(material)
                          && hnLowResolutionTile(atlasHalfTile);
        vec3 detailPos=relativePos;
        #if defined HN_OVERWORLD && HN_DEPTH_MODE == 2
            detailPos-=meshOffset;
        #endif
        #if HN_DEPTH_MODE == 1
            if(nativeSurface && materialFootprint<0.022)
                detailPos=hnParallax(material,relativePos,geometryNormal,materialFootprint,atlasMidpoint,atlasHalfTile,
                                     dpdx,dpdy,pigmentDX,pigmentDY,materialUV);
        #endif
        if(nativeSurface && material==128)
            base=hnBoardStock(gtexture,atlasMidpoint,tint.rgb,base);
        else if(materialFootprint<0.075 && ((nativeSurface && !hnCobble(material)) ||
                (material==113 && !authored && hnLowResolutionTile(atlasHalfTile))))
            base=hnGroundSample(materialUV,atlasMidpoint,atlasHalfTile,tint.rgb,base,materialFootprint,
                                hnContinuousFace(material,geometryNormal));
    #endif
    #if defined HN_TERRAIN || defined HN_TRANSLUCENT
        if(hnMolten(material)) {
            // Some fluid meshes submit an axial normal for sloping tops.
            // Quantize the measured slope to suppress derivative jitter.
            vec3 plane=cross(dpdx,dpdy);
            vec3 flowNormal=dot(plane,plane)>1e-20 ? normalize(plane) : geometryNormal;
            flowNormal=round(flowNormal*64.0)/64.0;
            moltenRadiance=surfaceMaterial.w>0.0 ? base*surfaceMaterial.w*5.0 :
                hnLava(base,relativePos,flowNormal,materialFootprint,frameTimeCounter,material==113);
            // Record the same radiant source for direct display and GI.
            surfaceMaterial.w=0.0;
        }
    #endif
    #if defined HN_TERRAIN && HN_NATURAL_RELIEF == 1
        if ((material==110 || material==111) && !authored)
            n=hnNaturalNormal(relativePos,geometryNormal,materialFootprint,material==111);
        #if defined HN_OVERWORLD && HN_DIAGNOSTIC != 1
            if (!authored) {
                if(material==106)
                    hnGlacier(relativePos,geometryNormal,materialFootprint,base,n,optical,surfaceMaterial.z);
                else if(material==114) {
                    hnSnow(relativePos,geometryNormal,materialFootprint,base,n,optical);
                    surfaceMaterial.yz=vec2(0.82,0.24);
                }
                else if(material==110 || material==111 || material==129)
                    base=hnStrata(relativePos,base,materialFootprint,material==111);
                #if HN_PATINA > 0
                    if(material==110 || material==111 || hnTimberBlock(material) || material==128 || material==129 || hnMetal(material))
                        hnWeatherSurface(material,relativePos,geometryNormal,materialFootprint,illumination.y,ao,base,n);
                #endif
            }
        #endif
    #endif
    #if defined HN_TERRAIN && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
        if(nativeSurface && hnCrafted(material)) {
            hnCraftedMaterial(material,hnDepthWorld(detailPos),geometryNormal,materialFootprint,base,n,ao,optical,surfaceMaterial);
        } else if(nativeSurface) {
            #if HN_STYLE == 0
                // Anchor the generated material on the undisplaced face.
                // Keep mesh normals, joints and silhouettes continuous.
                vec3 grid=(detailPos+fract(cameraPosition))*16.0;
                vec3 snap=(0.5-fract(grid))*(1.0-abs(geometryNormal))/16.0;
                detailPos+=snap*(1.0-smoothstep(0.030,0.060,materialFootprint));
            #endif
            hnSurfaceDetail(material,detailPos,geometryNormal,materialFootprint,base,n);
            hnGeneratedMaterial(material,detailPos,geometryNormal,materialFootprint,base,n,ao,optical,surfaceMaterial);
            #if defined HN_OVERWORLD && HN_DEPTH_MODE == 2
                if(hnTimberBlock(material) && dot(meshNormal,meshNormal)>0.25) {
                    vec3 macro=normalize(meshNormal);
                    vec3 tangent=n-geometryNormal*dot(n,geometryNormal);
                    n=normalize(macro+tangent-macro*dot(macro,tangent));
                }
            #endif
            #if HN_GROUND_EDGES == 1 && defined HN_OVERWORLD
                hnGroundEdges(material,relativePos,geometryNormal,materialFootprint,base,n);
                #if HN_VEGETATION > 0
                    hnRootFringe(material,relativePos,plantLocal,geometryNormal,materialFootprint,base,n);
                #endif
            #endif
        }
        #if defined HN_OVERWORLD && HN_GROUND_EDGES == 1
            if(nativeSurface) {
                vec3 unshifted=relativePos;
                #if HN_DEPTH_MODE == 2
                    unshifted-=meshOffset;
                #endif
                hnDressEdges(material,unshifted,geometryNormal,materialFootprint,n);
            }
        #endif
    #endif
    #if defined HN_OVERWORLD && defined HN_TERRAIN && HN_VEGETATION > 0 && HN_DIAGNOSTIC != 1
        #ifdef HN_FLOWER_HEADS
        if(hnFlowerSurface && !authored) {
            surfaceMaterial.z=hnPetalTransmission;
        } else if(hnSprigNormal.z>0.0 && !authored) {
            hnSprigSurface(geometryNormal,plantLocal,material,n,ao,surfaceMaterial.z);
        } else
        #endif
        if(!authored && hnFoliage(material))
            hnPlantSurface(material,relativePos+cameraPosition,plantLocal,geometryNormal,materialFootprint,illumination.y,base,n,ao,surfaceMaterial.z);
    #endif
    #if defined HN_TERRAIN && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
        if(!grown && !hnMolten(material) && optical.a<0.0)
            hnMissingFinish(material,detailPos,geometryNormal,materialFootprint,base,authored,alpha,n,ao,optical,surfaceMaterial);
    #endif
    #if defined HN_NETHER && defined HN_TERRAIN && HN_THERMAL > 0 && HN_DIAGNOSTIC == 0
        if(!authored && (material==110 || material==126))
            moltenRadiance+=hnHeatSurface(material,relativePos,geometryNormal,materialFootprint,illumination.x,ao,base,n);
    #endif
    #if defined HN_OVERWORLD && defined HN_TERRAIN && HN_DEPTH_MODE == 2 && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_GROUND_EDGES == 1 && HN_DIAGNOSTIC == 0
        // Extra strips carry linear pigment and local growth coordinates.
        if(material==190) {
            vec3 face=vec3(2.0*tint.r-1.0,0.0,2.0*tint.g-1.0);
            vec3 wood=hnGroundSample(atlas,atlasMidpoint,atlasHalfTile,vec3(1.0),
                                     vec3(0.112,0.062,0.032),materialFootprint,true);
            vec3 barkNormal=face;
            hnSurfaceDetail(115,meshNormal,face,materialFootprint,wood,barkNormal);
            vec3 slope=barkNormal-face*dot(face,barkNormal);
            n=normalize(n+slope-n*dot(n,slope));
            float pore=hnNoise(vec2(dot(meshNormal.xz,abs(face.zx))*92.0,meshNormal.y*64.0));
            base=mix(vec3(0.035,0.018,0.008),wood,0.38+0.62*tint.b)*(0.83+0.31*pore);
            ao*=mix(0.59,0.96,tint.b);
            optical=vec4(vec3(0.034),0.79+0.13*pore);
            surfaceMaterial=vec4(0.0,0.73,0.0,0.0);
        } else if(material==191) {
            float rib=1.0-smoothstep(0.0,0.21,abs(meshNormal.x));
            base=tint.rgb*(0.94+0.23*rib);
            ao*=mix(0.48,1.0,meshNormal.y);
            optical=vec4(vec3(0.016),0.91);
            surfaceMaterial=vec4(0.0,0.83,0.34,0.0);
        } else if(material==197) {
            base=tint.rgb*(0.92+0.14*sin(34.0*meshNormal.x+1.1*sin(12.0*meshNormal.y)));
            ao*=mix(0.68,0.96,meshNormal.y);
            optical=vec4(vec3(0.032),0.85);
            surfaceMaterial=vec4(0.0,0.82,0.0,0.0);
        }
    #endif
    vec3 sun=hnSunWorld();
    #if defined HN_TERRAIN && defined HN_OVERWORLD && HN_TERRAIN_AIR == 1 && HN_DIAGNOSTIC == 0
        if(!authored && (material==110 || hnTimberBlock(material) || material==129))
            hnFrost(cameraPosition+relativePos,geometryNormal,materialFootprint,sun,illumination.y,base,n);
    #endif
    vec3 visibility=vec3(1.0);
    #if defined HN_OVERWORLD && (defined HN_TERRAIN || defined HN_ENTITY || defined HN_TRANSLUCENT || defined HN_BLOCK)
        if(illumination.y>0.39) {
            // The shadow atlas stores the original solid face. Comparing
            // a trough to that plane creates diagonal self-shadow bands.
            vec3 receiverPos=relativePos;
            #if defined HN_TERRAIN && HN_DEPTH_MODE == 2
                receiverPos-=meshOffset;
            #endif
            visibility=hnVisibilityRGB(receiverPos,geometryNormal,sun.y>=0.0 ? sun : -sun);
            #if HN_DIAGNOSTIC != 5
                visibility*=hnCloudVisibility(relativePos,sun,rainStrength,frameTimeCounter);
            #endif
        }
    #endif
    #if defined HN_WEATHER && defined HN_OVERWORLD
        // Give the existing weather geometry local sky and lamp color.
        // Snow and pale flakes retain more coverage than blue rain ribbons.
        float drop=smoothstep(0.08,0.38,texel.b-texel.r);
        vec3 scattered=hnSkyFill(sun,rainStrength)*(0.35+1.12*illumination.y)
                      +0.41*hnBlockLight(illumination.x);
        vec3 color=scattered*mix(vec3(1.0),vec3(0.73,0.89,1.0),drop);
        alpha*=mix(0.75,0.215,drop)*smoothstep(0.32,1.6,length(relativePos));
    #elif defined HN_UNLIT
        vec3 color=base;
    #else
        vec3 color=hnShadeMaterial(base,n,relativePos,illumination,ao,material,sun,visibility,optical,surfaceMaterial,keyOnly);
        #if defined HN_TERRAIN && defined HN_OVERWORLD && HN_TERRAIN_AIR == 1 && HN_DIAGNOSTIC == 0
            if(material==110 || material==114 || material==129) {
                vec3 glow=hnPeakLight(cameraPosition+relativePos,n,sun,illumination.y,visibility,base);
                color+=glow;
                keyOnly+=glow;
            }
            #if HN_BIOME_AIR == 1
                if(material==111 && geometryNormal.y>0.8 && hnDustAir>0.01)
                    color+=hnSaltation(cameraPosition+relativePos,materialFootprint,illumination.y,sun,visibility);
            #endif
        #endif
        #if defined HN_OVERWORLD && defined HN_TERRAIN && HN_CAVERNS == 1 && HN_DIAGNOSTIC == 0
            if(!authored) color=hnCaveMaterial(material,relativePos+cameraPosition,n,base,illumination,materialFootprint,color);
        #endif
        #if defined HN_TERRAIN && defined HN_OVERWORLD && HN_NATURAL_RELIEF == 1 && HN_PATINA > 0 && HN_DIAGNOSTIC == 0
            if(!authored && (hnTimberBlock(material) || material==128 || hnMetal(material) || material==110 || material==111 || material==114)) {
                vec3 sheen=hnGrainLight(material,relativePos,n,geometryNormal,base,sun.y>=0.0 ? sun : -sun,materialFootprint);
                sheen*=hnDirectLight(sun,rainStrength)*visibility*smoothstep(0.43,0.93,illumination.y);
                color+=sheen;
                keyOnly+=sheen;
            }
        #endif
        #if (defined HN_TERRAIN || defined HN_TRANSLUCENT) && (HN_DIAGNOSTIC < 5 || HN_DIAGNOSTIC > 8)
            color+=moltenRadiance;
            #if defined HN_NETHER && defined HN_TERRAIN && HN_NETHER_LIGHT > 0 && HN_DIAGNOSTIC == 0
                // Only the colored tips of native hyphae catch light. Leave
                // the supporting fibers dark and preserve authored emission.
                if(!authored && (material==185 || material==186) && surfaceMaterial.w<=0.0) {
                    bool warped=material==185;
                    float dye=warped ? max(base.g,base.b)-base.r : base.r-base.g;
                    float knot=hnNoise((cameraPosition.xz+relativePos.xz)*3.8+
                                       vec2(1.2,2.4)*(cameraPosition.y+relativePos.y));
                    float rim=smoothstep(0.045,0.39,dye)*smoothstep(0.29,0.75,knot);
                    color+=base*rim*(warped ? vec3(0.5,1.0,1.45) : vec3(1.22,0.65,0.56));
                }
            #endif
        #endif
    #endif
    #ifdef HN_TRANSLUCENT
        float spraySeed=0.0;
        vec2 screen=gl_FragCoord.xy/vec2(viewWidth,viewHeight);
        #ifdef HN_OVERWORLD
            if(material==101 || material==109) {
                vec4 meshSlope=vec4(0.0);
                vec3 restPos=relativePos;
                #if HN_WAVE_MESH > 0
                    meshSlope=waveSlope;
                    restPos=originalWaterPos;
                #endif
                color=hnWaterMesh(relativePos,n,tint.rgb,illumination,sun,hnLuma(visibility),screen,frameTimeCounter,rainStrength,isEyeInWater==1,material==101,currentSlope,meshSlope,restPos,spraySeed);
                alpha=1.0;
            }
        #endif
        if(material==103) {
            color=hnIce(relativePos,n,texel.rgb,color,screen);
            alpha=1.0;
        }
    #endif
    #if defined HN_SPRITE && defined HN_OVERWORLD && HN_SPLASH_LIGHT == 1
        if(hnSplash(material,texel,tint)) {
            float open=illumination.y*illumination.y;
            vec3 fill=hnSkyFill(sun,rainStrength)*open+0.53*hnBlockLight(illumination.x);
            vec3 key=hnDirectLight(sun,rainStrength)*smoothstep(0.93,1.0,illumination.y);
            float glint=hnSplashGlint(texel.g,relativePos);
            color=vec3(0.78,0.93,1.0)*(fill*(1.27+0.71*glint)+0.28*key);
            alpha*=mix(0.32,0.64,glint)*smoothstep(0.1,1.45,length(relativePos));
            if(alpha<0.005) discard;
        }
    #endif
    #if HN_DIAGNOSTIC == 5
        color=vec3(0.0);
        #if defined HN_OVERWORLD && (defined HN_TERRAIN || defined HN_ENTITY || defined HN_BLOCK)
            if (illumination.y>0.39) color=visibility;
        #endif
    #elif HN_DIAGNOSTIC == 12
        color=vec3(illumination.x,0.0,illumination.y);
    #elif HN_DIAGNOSTIC >= 6 && HN_DIAGNOSTIC <= 8 && (defined HN_UNLIT || defined HN_WEATHER)
        color=vec3(0.0);
    #endif
    gl_FragData[0]=vec4(color,alpha);
    #if defined HN_OVERWORLD && defined HN_TRANSLUCENT && HN_WAVE_MESH > 0 && HN_SPINDRIFT == 1 && HN_DIAGNOSTIC == 0
        // Deferred lighting has consumed the opaque receiver by this point.
        // Reuse its storage only for the remaining composite pass.
        gl_FragData[1]=vec4(spraySeed,0.0,1.0,1.0);
    #endif
    #if !defined HN_TRANSLUCENT && !defined HN_SPRITE
        // Square-root albedo and the dominant block face. Zero skips the
        // receiver. Self-luminous texels may still illuminate nearby faces.
        vec4 receiver=vec4(0.0);
        #if defined HN_TERRAIN || defined HN_BLOCK || defined HN_ENTITY
            if(!hnGlowing(material) && (optical.a>=0.0 ? surfaceMaterial.x<0.5 : !hnMetal(material))) {
                vec3 d=abs(geometryNormal);
                float axis=d.x>max(d.y,d.z) ? (geometryNormal.x>0.0 ? 1.0 : 2.0)
                          : d.y>d.z ? (geometryNormal.y>0.0 ? 3.0 : 4.0) : (geometryNormal.z>0.0 ? 5.0 : 6.0);
                receiver=vec4(sqrt(max(base,vec3(0.0))),axis/6.0);
                #if defined HN_TERRAIN && defined HN_OVERWORLD
                    // Use the interval just above +Y for a wet film mask.
                    // The largest offset remains below half a face code.
                    if(axis==3.0 && rainStrength>0.0 && material!=103 && !hnFoliage(material) && material!=106 &&
                       (material!=135 || authored) && !grown && n.y>0.985) {
                        receiver.a+=0.073*hnFilm(relativePos,illumination.y,rainStrength)*(1.0-0.52*surfaceMaterial.y);
                    }
                #endif
            }
        #endif
        #if defined HN_OVERWORLD && HN_TRACE_GI >= 2
            #ifdef HN_TERRAIN
                if(hnFoliage(material)) receiver=vec4(0.0);
            #else
                receiver=vec4(0.0);
            #endif
        #endif
        #ifdef HN_TERRAIN
            if(material==104 || material==108 || material==122 || material==123 || surfaceMaterial.w>0.0) receiver=vec4(0.0,0.0,0.0,0.04);
            if(hnMolten(material)) receiver=vec4(sqrt(clamp(moltenRadiance/8.0,0.0,1.0)),0.0);
        #endif
        gl_FragData[1]=receiver;
        #if defined HN_OVERWORLD && HN_MATERIAL_REFLECTIONS == 1
            vec4 mirrorNormal=vec4(0.0);
            vec4 mirrorColor=vec4(0.0);
            #ifdef HN_TERRAIN
                if (optical.a>=0.0 || hnMetal(material)) {
                    vec3 fresnel=optical.a>=0.0 ? optical.rgb : mix(vec3(0.38),base,0.72);
                    float rough=optical.a>=0.0 ? optical.a : 0.29;
                    mirrorNormal=vec4(n,rough);
                    mirrorColor=vec4(fresnel,illumination.y);
                }
            #endif
            gl_FragData[2]=mirrorNormal;
            gl_FragData[3]=mirrorColor;
            #if HN_CONTACT_SHADOWS == 1
                gl_FragData[4]=vec4(keyOnly,1.0);
            #endif
        #elif defined HN_OVERWORLD && HN_CONTACT_SHADOWS == 1
            gl_FragData[2]=vec4(keyOnly,1.0);
        #endif
    #endif
}
