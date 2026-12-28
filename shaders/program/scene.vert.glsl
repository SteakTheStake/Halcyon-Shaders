#if defined HN_NETHER && defined HN_TERRAIN
    #extension GL_ARB_shader_image_load_store : enable
#endif
#include "/lib/settings.glsl"
#if defined HN_NETHER && defined HN_TERRAIN && HN_NETHER_LIGHT > 0
    uniform vec3 cameraPosition;
    uniform int renderStage;
    in vec4 at_midBlock;
    layout(r32ui) uniform uimage3D hnCells;

    // Only the deferred compute passes read these IDs, after opaque terrain.
    // The map is cleared each frame. All corners vote for the same voxel.
    void hnNetherCell(vec3 p,int kind) {
        ivec3 cell=ivec3(floor(p+fract(cameraPosition)+at_midBlock.xyz/64.0))+ivec3(32,16,32);
        if(any(lessThan(cell,ivec3(0))) || any(greaterThanEqual(cell,ivec3(64,32,64)))) return;
        bool source=kind==102 || kind==104 || kind==108 || kind==113 ||
                    kind==122 || kind==123 || (kind>=184 && kind<=186);
        if(source || renderStage==MC_RENDER_STAGE_TERRAIN_SOLID)
            imageAtomicMax(hnCells,cell,source ? uint(kind) : 1u);
    }
#endif
uniform mat4 gbufferModelViewInverse;
#if defined HN_OVERWORLD && defined HN_TERRAIN && HN_GROUND_EDGES == 1 && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0 && HN_LABPBR == 0
    #define HN_GROUND_VERTEX
#endif
#if defined HN_OVERWORLD && defined HN_TERRAIN && (HN_VEGETATION > 0 || defined HN_GROUND_VERTEX)
    uniform mat4 gbufferModelView;
    uniform vec3 cameraPosition;
    in vec4 at_midBlock;
#endif
#ifdef HN_GROUND_VERTEX
    #include "/lib/ground_edges.glsl"
#endif
#if defined HN_OVERWORLD && defined HN_TERRAIN && HN_VEGETATION > 0
    uniform float frameTimeCounter;
    uniform float rainStrength;
    out vec3 plantLocal;
    #include "/lib/flora.glsl"
#endif
#if defined HN_OVERWORLD && defined HN_WEATHER
    uniform mat4 gbufferModelView;
    uniform float frameTimeCounter;
    uniform float rainStrength;
    #include "/lib/wind.glsl"
#endif
#if defined HN_OVERWORLD && defined HN_TRANSLUCENT && HN_WAVE_MESH > 0
    uniform mat4 gbufferModelView;
    uniform vec3 cameraPosition;
    uniform float frameTimeCounter;
    uniform float rainStrength;
    #include "/lib/water_mesh.glsl"
    out vec4 waveSlope;
    out vec3 originalWaterPos;
#endif
#if defined HN_TERRAIN && (HN_LABPBR == 1 || (HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0))
    in vec2 mc_midTexCoord;
    flat out vec2 atlasMidpoint;
    flat out vec2 atlasHalfTile;
#endif
#if defined HN_TERRAIN || defined HN_TRANSLUCENT || (defined HN_SPRITE && defined IRIS_PARTICLE_PROPERTIES_SUPPORT)
    #define HN_READ_ID
    in vec2 mc_Entity;
#endif
#if defined HN_OVERWORLD && defined HN_TERRAIN && HN_DEPTH_MODE == 2
    out vec3 meshOffset;
    out vec3 meshNormal;
#endif
out vec2 atlas;
out vec2 illumination;
out vec4 tint;
out vec3 relativePos;
out vec3 faceNormal;
flat out int material;
void main() {
    #if defined HN_OVERWORLD && defined HN_TERRAIN && HN_DEPTH_MODE == 2
        meshOffset=vec3(0.0);
        meshNormal=vec3(0.0);
    #endif
    vec4 eye=gl_ModelViewMatrix*gl_Vertex;
    gl_Position=gl_ProjectionMatrix*eye;
    relativePos=(gbufferModelViewInverse*eye).xyz;
    #if defined HN_OVERWORLD && defined HN_WEATHER
        // Shear about the viewer's height. The descending end of each
        // streak travels downwind. Limit reach for high weather curtains.
        relativePos.xz-=hnWind(frameTimeCounter)*clamp(relativePos.y,-9.0,9.0)*(0.14*rainStrength);
        gl_Position=gl_ProjectionMatrix*(gbufferModelView*vec4(relativePos,1.0));
    #endif
    #if defined HN_OVERWORLD && defined HN_TERRAIN && HN_VEGETATION > 0
        plantLocal=vec3(0.5)-at_midBlock.xyz/64.0;
        int plant=int(mc_Entity.x+0.5);
        if(hnFoliage(plant)) {
            vec3 move=hnPlantOffset(plant,relativePos,plantLocal,cameraPosition,frameTimeCounter,rainStrength);
            relativePos+=move;
            gl_Position=gl_ProjectionMatrix*(eye+gbufferModelView*vec4(move,0.0));
        }
    #endif
    faceNormal=mat3(gbufferModelViewInverse)*(gl_NormalMatrix*gl_Normal);
    atlas=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    illumination=clamp(((gl_TextureMatrix[1]*gl_MultiTexCoord1).xy*16.0-0.5)/15.0,0.0,1.0);
    tint=gl_Color;
    #if defined HN_TERRAIN && (HN_LABPBR == 1 || (HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0))
        atlasMidpoint=(gl_TextureMatrix[0]*vec4(mc_midTexCoord,0,1)).xy;
        atlasHalfTile=abs(atlas-atlasMidpoint);
    #endif
    #ifdef HN_READ_ID
        material=int(mc_Entity.x+0.5);
        #if defined HN_NETHER && defined HN_TERRAIN && HN_NETHER_LIGHT > 0
            hnNetherCell(relativePos,material);
        #endif
        // Soul sand inherits sand relief. Keep magma distinct from lava.
        if(material==112) material=111;
    #else
        material=0;
    #endif
    #if defined HN_GROUND_VERTEX && HN_DEPTH_MODE != 2
        if(hnUprightBark(material) && at_midBlock.y>31.0) {
            vec3 flare=hnRootFlare(relativePos,at_midBlock.xyz/64.0);
            relativePos+=flare;
            gl_Position=gl_ProjectionMatrix*(eye+gbufferModelView*vec4(flare,0.0));
        }
    #endif
    #if defined HN_OVERWORLD && defined HN_TRANSLUCENT && HN_WAVE_MESH > 0
        waveSlope=vec4(0.0);
        originalWaterPos=relativePos;
        if (material==101 && HN_WAVE_STRENGTH>0.0) {
            float coast=hnShoreCorner(relativePos);
            float weight;
            vec2 slope;
            vec3 offset=hnWaterOffset(relativePos,frameTimeCounter,rainStrength,slope,weight);
            float taper=1.0-0.76*coast;
            waveSlope=vec4(slope*taper,weight*taper,coast);
            offset*=taper;
            if (any(notEqual(offset,vec3(0.0)))) {
                relativePos+=offset;
                gl_Position=gl_ProjectionMatrix*(gbufferModelView*vec4(relativePos,1.0));
            }
        }
    #endif
}
