#extension GL_ARB_shader_image_load_store : enable
#include "/lib/settings.glsl"
uniform mat4 shadowModelViewInverse;
uniform vec3 cameraPosition;
in vec4 at_midBlock;
in vec2 mc_Entity;
flat out int casterMaterial;
out vec3 casterTint;
#if HN_SURFACE_DETAIL > 0 && HN_NATURAL_RELIEF == 1 && HN_DIAGNOSTIC == 0 && HN_VEGETATION > 0
    #define HN_BOTANICAL_CASTER
    in vec2 mc_midTexCoord;
    flat out vec4 plantTile;
    out vec3 plantRelative;
    out vec3 casterLocal;
#endif
#if HN_VEGETATION > 0
    uniform mat4 shadowModelView;
    uniform float frameTimeCounter;
    uniform float rainStrength;
    #include "/lib/flora.glsl"
#endif
#if defined HN_OVERWORLD && HN_GROUND_EDGES == 1 && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
    #define HN_SOIL_WRITE
    layout(r32ui) uniform uimage3D hnSoil;
    #if HN_DEPTH_MODE == 2
        #include "/lib/mesh_faces.glsl"
        #if HN_LABPBR == 1
            #ifndef HN_BOTANICAL_CASTER
                in vec2 mc_midTexCoord;
            #endif
            uniform sampler2D normals, specular, gtexture;
            #include "/lib/lab_flags.glsl"
        #endif
    #endif
#endif
#if defined HN_SOIL_WRITE || HN_CURRENT >= 2 || HN_WAVE_MESH > 0 || HN_LAMPLIGHT == 1 || HN_FLOOD_GI == 1 || HN_LOCAL_REFLECTIONS == 1
    uniform int renderStage;
    layout(r32ui) uniform uimage3D hnCells;
    #if HN_LAMPLIGHT == 1
        layout(r32ui) uniform uimage3D hnEmitters;
        #include "/lib/local_light_grid.glsl"

        void hnRecordEmitter(vec3 center, int material) {
            ivec3 block = ivec3(floor(center + mod(floor(cameraPosition),8.0)));
            ivec3 bin = ivec3(floor(vec3(block)/8.0));
            ivec3 address = bin + hnBinOrigin;
            if (any(lessThan(address,ivec3(0))) ||
                any(greaterThanEqual(address,hnBinSize))) return;
            ivec3 offset = block - bin * 8;
            // Prefer the emitter closest to the bin center. Ties use the packed cell.
            uint priority = uint(23 - int(dot(abs(vec3(offset)*2.0-7.0),vec3(1.0))));
            uint packedCell = uint(offset.x + 8*offset.y + 64*offset.z);
            uint color = (material==108 ? 1u : material==122 ? 2u : material==123 ? 3u : 0u) << 9u;
            imageAtomicMax(hnEmitters,address,(priority << 11u) | color | packedCell);
        }
    #endif
    const float voxelDistance = 48.0;

    void hnRecord() {
        bool liquid = renderStage == MC_RENDER_STAGE_TERRAIN_TRANSLUCENT;
        if (!liquid && renderStage != MC_RENDER_STAGE_TERRAIN_SOLID
                    && renderStage != MC_RENDER_STAGE_TERRAIN_CUTOUT
                    && renderStage != MC_RENDER_STAGE_TERRAIN_CUTOUT_MIPPED) return;
        vec3 relative = (shadowModelViewInverse * (gl_ModelViewMatrix * gl_Vertex)).xyz;
        vec3 center = relative + fract(cameraPosition) + at_midBlock.xyz / 64.0;
        ivec3 cell = ivec3(floor(center)) + ivec3(32,16,32);
        if (any(lessThan(cell,ivec3(0))) || any(greaterThanEqual(cell,ivec3(64,32,64)))) return;
        int id = int(mc_Entity.x + 0.5);
        #ifdef HN_SOIL_WRITE
            // Keep the brightest turf tint submitted for this cell. A solid
            // sentinel distinguishes known foundations from unmeshed soil.
            if (!liquid) {
                #if HN_DEPTH_MODE == 2 && HN_VEGETATION > 0
                    // A cutout canopy leaves the solid occupancy byte empty.
                    // Reserve bit 23 of an empty cell for the log geometry.
                    if(hnCanopy(id) && renderStage!=MC_RENDER_STAGE_TERRAIN_SOLID &&
                       dot(relative,relative)<196.0) {
                        #if HN_LABPBR == 1
                            vec2 mid=(gl_TextureMatrix[0]*vec4(mc_midTexCoord,0,1)).xy;
                            if(hnLabNeutralAt(normals,specular,mid))
                        #endif
                        imageAtomicOr(hnSoil,cell,0x00800000u);
                    }
                #endif
                bool selected=hnGroundMaterial(id);
                if (selected || renderStage==MC_RENDER_STAGE_TERRAIN_SOLID) {
                    uint soil=uint(selected ? id : 1)<<24u;
                    if(id==135 && max(gl_Color.r,gl_Color.g)-gl_Color.b>0.045) {
                        uvec3 rgb=uvec3(clamp(gl_Color.rgb,0.0,1.0)*255.0+0.5);
                        soil|=(rgb.g<<16u)|(rgb.r<<8u)|rgb.b;
                    }
                    imageAtomicMax(hnSoil,cell,soil);
                    #if HN_DEPTH_MODE == 2
                        // A completely buried foundation emits no vertices.
                        // Record all sides as well as the ends. A horizontal
                        // beam rests on a bark face, not on an axial cap.
                        if(hnTimberBlock(id)) {
                            uint flags=hnMeshFace(gl_Normal);
                            #if HN_LABPBR == 1
                                // Side and end sprites may come from different
                                // packs. A mapped face pins the entire log.
                                if(dot(relative,relative)<729.0) {
                                    vec2 mid=(gl_TextureMatrix[0]*vec4(mc_midTexCoord,0,1)).xy;
                                    vec2 uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
                                    vec2 size=2.0*abs(uv-mid)*vec2(textureSize(gtexture,0));
                                    if(size.x>16.55 || !hnLabNeutralAt(normals,specular,mid)) flags|=64u;
                                }
                            #endif
                            imageAtomicOr(hnSoil,cell,flags);
                        } else if(hnCrafted(id)) {
                            imageAtomicOr(hnSoil,cell,hnMeshFace(gl_Normal));
                        }
                    #endif
                }
            }
        #endif
        // Max picks the highest submitted corner regardless of draw order.
        // Zero is unknown. Water takes precedence over waterlogged cutouts.
        bool emitter = id == 104 || id == 108 || id == 122 || id == 123;
        #if HN_LAMPLIGHT == 1
            if (emitter && !liquid) hnRecordEmitter(center,id);
        #endif
        uint code = emitter ? (id == 108 ? 5u : 4u) : (renderStage == MC_RENDER_STAGE_TERRAIN_SOLID ? 3u : 1u);
        #if HN_CURRENT >= 2
            if(id==112 || id==113) code=6u;
        #endif
        if (liquid) {
            if (id != 101) return;
            code = 128u + uint(clamp(32.0 - at_midBlock.y,0.0,64.0));
        }
        imageAtomicMax(hnCells,cell,code);
    }
#endif
out vec2 atlas;
void main() {
    #if defined HN_SOIL_WRITE || HN_CURRENT >= 2 || HN_WAVE_MESH > 0 || HN_LAMPLIGHT == 1 || HN_FLOOD_GI == 1 || HN_LOCAL_REFLECTIONS == 1
        hnRecord();
    #endif
    atlas=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    casterMaterial=int(mc_Entity.x+0.5);
    casterTint=gl_Color.rgb;
    #ifdef HN_BOTANICAL_CASTER
        vec2 center=(gl_TextureMatrix[0]*vec4(mc_midTexCoord,0,1)).xy;
        plantTile=vec4(center,abs(atlas-center));
        plantRelative=vec3(0.0);
        casterLocal=vec3(0.5)-at_midBlock.xyz/64.0;
    #endif
    gl_Position=ftransform();
    #if HN_VEGETATION > 0
        if(hnFoliage(casterMaterial)) {
            vec4 eye=gl_ModelViewMatrix*gl_Vertex;
            vec3 rel=(shadowModelViewInverse*eye).xyz;
            vec3 move=hnPlantOffset(casterMaterial,rel,vec3(0.5)-at_midBlock.xyz/64.0,cameraPosition,frameTimeCounter,rainStrength);
            gl_Position=gl_ProjectionMatrix*(eye+shadowModelView*vec4(move,0.0));
            #ifdef HN_BOTANICAL_CASTER
                plantRelative=rel+move;
            #endif
        }
    #endif
}
