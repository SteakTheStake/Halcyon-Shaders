#include "/lib/settings.glsl"
#if HN_CURRENT >= 2 || HN_WAVE_MESH > 0
uniform int renderStage;
#endif
uniform sampler2D gtexture;
in vec2 atlas;
/* RENDERTARGETS: 0 */
void main() {
    #if HN_CURRENT >= 2 || HN_WAVE_MESH > 0
        if (renderStage == MC_RENDER_STAGE_TERRAIN_TRANSLUCENT) discard;
    #endif
    if (texture(gtexture,atlas).a<0.3) discard;
    gl_FragData[0]=vec4(1.0);
}
