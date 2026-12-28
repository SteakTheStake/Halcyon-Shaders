#define HN_DIAGNOSTIC 0 // [0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20]
#define HN_BIOME_AIR 1 // [0 1]
#define HN_METER 0 // [0 1 2 3]
#define HN_TRACE_GI 0 // [0 1 2 3 4]
#define HN_SHUTTER 0 // [0 1 2 4 8 16 30]
#define HN_TRAILS 0 // [0 1]
#define HN_TEMPORAL_AA 0 // [0 1]
#define HN_FILM 1 // [0 1]
#define HN_PLANKTON 0 // [0 1]
#define HN_BLACK_HOLE 1 // [0 1]
#define HN_ORB_SIZE 1.0 // [0.65 0.8 1.0 1.25 1.50]
#define HN_RAIN_CURTAINS 1 // [0 1]
#define HN_LAVA_DETAIL 1 // [0 1 2]
#define HN_LAVA_INTENSITY 1.0 // [0.5 0.75 1.0 1.25 1.5]
#define HN_DISPERSION 0 // [0 1]
#define HN_FLOOD_GI 0 // [0 1]
#define HN_CONTACT_SHADOWS 0 // [0 1]
#define HN_EFFECT_RESOLUTION 50 // [50 75 100]
#define HN_LOCAL_REFLECTIONS 0 // [0 1]
#define HN_MATERIAL_REFLECTIONS 0 // [0 1]
#define HN_LABPBR 0 // [0 1]
#define HN_LIGHT_CONTRAST 1.25 // [0.85 1.0 1.15 1.25 1.40 1.60]
#define HN_LAMPLIGHT 0 // [0 1]
#define HN_WAVE_MESH 100 // [0 65 100 135]
#define HN_CAPILLARY 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define HN_FOAM 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define HN_SPINDRIFT 1 // [0 1]
#define HN_APERTURE 0.0 // [0.0 0.25 0.5 0.75 1.0 1.5]
#define HN_FOCUS_DISTANCE 8.0 // [2.0 3.0 5.0 8.0 12.0 20.0 35.0 60.0 100.0]
#define HN_AERIAL_DEPTH 1.0 // [0.0 0.5 1.0 1.5]
#define HN_NATURAL_RELIEF 1 // [0 1]
#define HN_CURRENT 1 // [0 1 2 3]
#define HN_GRID 16 // [0 8 16 32 64 128 256]
#define HN_BEVEL 0.38 // [0.10 0.2 0.3 0.38 0.45 0.55 0.65]
#define HN_SKY_SHAPE 1 // [0 1]
#define HN_END_COMPANIONS 1 // [0 1]
#define HN_COMET 1 // [0 1]
#define HN_PLANET_LIGHTNING 0 // [0 1]
#define HN_PLANET_SIZE 1.0 // [0.75 0.9 1.0 1.1 1.25]
#define HN_CLOUD_STEPS 9 // [3 5 7 9 12]
#define HN_SPLASH_LIGHT 1 // [0 1]
#define HN_WAVE_LAYERS 5 // [2 3 4 5 6]
#define HN_WAVE_STRENGTH 1.0 // [0.0 0.25 0.5 0.75 1.0 1.25 1.5 2.0]
#define HN_WATER_CLARITY 1.0 // [0.5 0.75 1.0 1.25 1.5 1.75 2.0]
#define HN_SHADOW_SAMPLES 9 // [1 3 5 9 16]
#define HN_INDIRECT_SAMPLES 14 // [0 4 8 10 14 22]
#define HN_AIR_SAMPLES 10 // [0 3 5 7 10 16]
#define HN_EDGE_AA 0.75 // [0.0 0.25 0.5 0.75 1.0]
#define HN_GLARE 0.12 // [0.0 0.04 0.08 0.12 0.16 0.2 0.24 0.32]
#define HN_EXPOSURE 0.0 // [-1.5 -1.0 -0.75 -0.5 -0.25 0.0 0.25 0.5 0.75 1.0 1.5]
#define HN_GRAIN 0.12 // [0.0 0.06 0.12 0.18 0.24 0.36 0.48]
#define HN_STOCK 1 // [0 1 2 3]
#define HN_REFLECT_STEPS 16 // [6 9 12 16 24]
const int shadowMapResolution = 4096; // [1024 2048 3072 4096 6144 8192]
const float shadowDistance = 128.0; // [64.0 96.0 128.0 160.0]
const float sunPathRotation = -25.0;
#define HN_DEPTH_MODE 2 // [0 1 2]
#define HN_GROUND_EDGES 1 // [0 1]
#define HN_FOUNDRY 1 // [0 1]
#define HN_SURFACE_DETAIL 1 // [0 1 2]
#define HN_PATINA 1 // [0 1 2]
#define HN_VEGETATION 1 // [0 1 2]
#define HN_LIGHT_GLASS 1 // [0 1]
#define HN_MOTES 1 // [0 1 2]
#define HN_CAVERNS 1 // [0 1]
#define HN_TERRAIN_AIR 1 // [0 1]
#define HN_NETHER_LIGHT 2 // [0 1 2]
#define HN_THERMAL 1 // [0 1 2]
#define HN_ORBIT 1 // [0 1]
#define HN_ECLIPSE 0 // [0 1 2 3]
#define HN_LENS_STYLE 0 // [0 1 2]
#define HN_SCOTOPIC 1 // [0 1]
bool hnCanopy(int m) { return m>=117 && m<=119; }
bool hnMetal(int m) { return m==107 || m==134; }
bool hnBark(int m) { return m==115 || (m>=138 && m<=142); }
bool hnTimberBlock(int m) { return hnBark(m) || (m>=144 && m<=149); }
bool hnLogEnd(int m) { return m==115 || m==138 || m==139 || (m>=144 && m<=146); }
bool hnGroundMaterial(int id) {
    return (id>=110 && id<=112) || id==114 || id==115 ||
           (id>=126 && id<=129) || (id>=135 && id<=142) || (id>=144 && id<=169);
}
vec3 hnTrunkAxis(int m) {
    return m==138 || m==141 || m==145 || m==148 ? vec3(1,0,0) : (m==139 || m==142 || m==146 || m==149 ? vec3(0,0,1) : vec3(0,1,0));
}
// Atlas wrapping and weathering must agree about which joins are continuous.
bool hnContinuousFace(int id,vec3 face) {
    if(hnTimberBlock(id)) return !hnLogEnd(id) || abs(dot(face,hnTrunkAxis(id)))<0.5;
    if(id==135) return face.y>0.99;
    return id==110 || id==111 || id==114 || id==136 || (id>=151 && id<=153)
        || (id>=155 && id<=157) || id==159 || id==164;
}

bool hnFlower(int m) { return m>=170 && m<=183; }
bool hnFoliage(int m) { return hnFlower(m) || m==105 || m==143 || (m>=117 && m<=121) || (m>=130 && m<=132); }
