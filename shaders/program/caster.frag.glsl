#include "/lib/settings.glsl"
#if HN_CURRENT >= 2 || HN_WAVE_MESH > 0 || HN_LIGHT_GLASS == 1
uniform int renderStage;
#endif
uniform sampler2D gtexture;
in vec2 atlas;
#if HN_LIGHT_GLASS == 1
    flat in int casterMaterial;
    in vec3 casterTint;
    #include "/lib/transmission.glsl"
    const vec4 shadowcolor0ClearColor=vec4(0.0,0.0,0.0,1.0);
#endif
/* RENDERTARGETS: 0 */
void main() {
    vec4 sampleColor=texture(gtexture,atlas);
    #if HN_LIGHT_GLASS == 1
        bool pane=renderStage==MC_RENDER_STAGE_TERRAIN_TRANSLUCENT && casterMaterial==116;
        if (renderStage==MC_RENDER_STAGE_TERRAIN_TRANSLUCENT && !pane) discard;
        if (sampleColor.a<(pane ? 0.005 : 0.3)) discard;
        // Store linear transmission and a pane tag in shadowcolor0.
        // Alpha 1 marks non-glass. A mixed footprint retains pane coverage.
        vec4 filterColor=vec4(0.0,0.0,0.0,1.0);
        if (pane || hnFoliage(casterMaterial)) {
            vec3 c=clamp(sampleColor.rgb*casterTint,0.0,1.0);
            vec3 pigment=mix(c/12.92,pow((c+0.055)/1.055,vec3(2.4)),step(vec3(0.04045),c));
            if (pane) filterColor=vec4(hnPaneTint(pigment,sampleColor.a),0.25);
            else filterColor.rgb=hnLeafTint(pigment);
        }
        gl_FragData[0]=filterColor;
    #else
        #if HN_CURRENT >= 2 || HN_WAVE_MESH > 0
            if (renderStage == MC_RENDER_STAGE_TERRAIN_TRANSLUCENT) discard;
        #endif
        if (sampleColor.a<0.3) discard;
        gl_FragData[0]=vec4(1.0);
    #endif
}
