#define HN_DIAGNOSTIC 0 // [0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20]
#define HN_BIOME_AIR 1 // [0 1]
#define HN_METER 0 // [0 1 2 3]
#define HN_TRACE_GI 0 // [0 1 2 3 4]
#define HN_SHUTTER 0 // [0 1 2 3 4 6 8 12 16 20 25 30 45 60]
#define HN_TRAILS 0 // [0 1]
#define HN_TEMPORAL_AA 0 // [0 1]
#define HN_FILM 1 // [0 1]
#define HN_PLANKTON 0 // [0 1]
#define HN_BLACK_HOLE 1 // [0 1]
#define HN_ORB_SIZE 1.0 // [0.5 0.55 0.6 0.65 0.7 0.75 0.8 0.85 0.9 0.95 1.0 1.05 1.1 1.15 1.2 1.25 1.3 1.35 1.4 1.45 1.50]
#define HN_RAIN_CURTAINS 1 // [0 1]
#define HN_LAVA_DETAIL 2 // [0 1 2]
#define HN_LAVA_INTENSITY 1.0 // [0.25 0.375 0.5 0.625 0.75 0.875 1.0 1.125 1.25 1.375 1.5 1.75 2.0]
#define HN_DISPERSION 1 // [0 1]
#define HN_FLOOD_GI 1 // [0 1]
#define HN_CONTACT_SHADOWS 1 // [0 1]
#define HN_EFFECT_RESOLUTION 100 // [25 50 75 100]
#define HN_LOCAL_REFLECTIONS 1 // [0 1]
#define HN_MATERIAL_REFLECTIONS 1 // [0 1]
#define HN_LABPBR 1 // [0 1]
#define HN_LIGHT_CONTRAST 1.25 // [0.75 0.8 0.85 0.9 0.95 1.0 1.05 1.1 1.15 1.2 1.25 1.3 1.35 1.40 1.45 1.5 1.55 1.60 1.65 1.7 1.75]
#define HN_LAMPLIGHT 1 // [0 1]
#define HN_WAVE_MESH 100 // [0 25 40 50 65 75 85 95 100 105 115 125 135 150 165]
#define HN_CAPILLARY 1.0 // [0.0 0.125 0.25 0.375 0.5 0.625 0.75 0.875 1.0 1.125 1.25 1.375 1.5 1.625 1.75 1.875 2.0]
#define HN_FOAM 1.0 // [0.0 0.125 0.25 0.375 0.5 0.625 0.75 0.875 1.0 1.125 1.25 1.375 1.5 1.625 1.75 1.875 2.0]
#define HN_SPINDRIFT 1 // [0 1]
#define HN_APERTURE 0.0 // [0.0 0.05 0.1 0.15 0.2 0.25 0.3 0.35 0.4 0.5 0.6 0.75 0.9 1.0 1.25 1.5 1.75 2.0]
#define HN_FOCUS_DISTANCE 8.0 // [0.5 0.75 1.0 1.25 1.5 1.75 2.0 2.5 3.0 3.5 4.0 5.0 6.0 7.0 8.0 10.0 12.0 16.0 20.0 25.0 35.0 45.0 60.0 80.0 100.0 128.0 192.0 256.0]
#define HN_AERIAL_DEPTH 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0]
#define HN_NATURAL_RELIEF 1 // [0 1]
#define HN_CURRENT 1 // [0 1 2 3]
#define HN_STYLE 0 // [0 1 2 3]
#define HN_GRID 16 // [0 8 16 32 64 128 256]
#define HN_BEVEL 0.38 // [0.05 0.10 0.15 0.2 0.25 0.3 0.35 0.38 0.4 0.45 0.5 0.55 0.6 0.65 0.7 0.75]
#define HN_SKY_SHAPE 1 // [0 1]
#define HN_END_COMPANIONS 1 // [0 1]
#define HN_COMET 1 // [0 1]
#define HN_PLANET_LIGHTNING 0 // [0 1]
#define HN_PLANET_SIZE 1.0 // [0.65 0.7 0.75 0.8 0.85 0.9 0.95 1.0 1.05 1.1 1.15 1.2 1.25 1.3 1.35]
#define HN_CLOUD_STEPS 24 // [2 3 4 5 6 7 8 9 10 12 14 16 20 24]
#define HN_SPLASH_LIGHT 1 // [0 1]
#define HN_WAVE_LAYERS 8 // [1 2 3 4 5 6 7 8]
#define HN_WAVE_STRENGTH 1.0 // [0.0 0.125 0.25 0.375 0.5 0.625 0.75 0.875 1.0 1.125 1.25 1.375 1.5 1.625 1.75 1.875 2.0]
#define HN_WATER_CLARITY 1.0 // [0.25 0.375 0.5 0.625 0.75 0.875 1.0 1.125 1.25 1.375 1.5 1.75 2.0 2.25 2.5 2.75 3.0]
#define HN_SHADOW_SAMPLES 36 // [1 3 5 9 16 25 36]
#define HN_INDIRECT_SAMPLES 40 // [0 4 6 8 10 12 14 16 18 20 22 24 28 32 36 40]
#define HN_AIR_SAMPLES 32 // [0 2 3 4 5 6 7 8 10 12 14 16 20 24 28 32]
#define HN_SHAFT_STRENGTH 1.0 // [0.0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1.0 1.1 1.2 1.3 1.4 1.5 1.6 1.7 1.8 1.9 2.0]
#define HN_EDGE_AA 0.75 // [0.0 0.125 0.25 0.375 0.5 0.625 0.75 0.875 1.0]
#define HN_GLARE 0.12 // [0.0 0.02 0.04 0.06 0.08 0.1 0.12 0.14 0.16 0.18 0.2 0.22 0.24 0.28 0.32 0.36 0.4]
#define HN_EXPOSURE 0.0 // [-3.0 -2.75 -2.5 -2.25 -2.0 -1.75 -1.5 -1.25 -1.0 -0.75 -0.5 -0.25 0.0 0.25 0.5 0.75 1.0 1.25 1.5 1.75 2.0 2.25 2.5 2.75 3.0]
#define HN_GRAIN 0.12 // [0.0 0.02 0.04 0.06 0.08 0.1 0.12 0.14 0.16 0.18 0.2 0.22 0.24 0.28 0.32 0.36 0.4 0.44 0.48]
#define HN_STOCK 1 // [0 1 2 3]
#define HN_REFLECT_STEPS 48 // [0 4 6 8 9 10 12 14 16 20 24 28 32 36 40 44 48]
const int shadowMapResolution = 10240; // [512 768 1024 1536 2048 2560 3072 3584 4096 5120 6144 7168 8192 9216 10240]
const float shadowDistance = 192.0; // [48.0 64.0 80.0 96.0 112.0 128.0 144.0 160.0 176.0 192.0 208.0 224.0 240.0 256.0]
const float sunPathRotation = -25.0;
#define HN_DEPTH_MODE 2 // [0 1 2]
#define HN_GROUND_EDGES 1 // [0 1]
#define HN_FOUNDRY 1 // [0 1]
#define HN_SURFACE_DETAIL 2 // [0 1 2]
#define HN_PATINA 2 // [0 1 2]
#define HN_VEGETATION 2 // [0 1 2]
#define HN_LIGHT_GLASS 1 // [0 1]
#define HN_MOTES 2 // [0 1 2]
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
bool hnCobble(int id) { return id>=187 && id<=189; }
bool hnCrafted(int id) { return id==128 || hnCobble(id) || (id>=165 && id<=169); }
bool hnGroundMaterial(int id) {
    return (id>=110 && id<=112) || id==114 || id==115 ||
           (id>=126 && id<=129) || (id>=135 && id<=142) || (id>=144 && id<=169) || hnCobble(id);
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
bool hnFoliage(int m) { return hnFlower(m) || m==105 || m==143 || (m>=117 && m<=121) || (m>=130 && m<=132) || (m>=192 && m<=196); }
