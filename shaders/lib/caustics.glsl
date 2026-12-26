#ifndef HN_CAUSTICS_GLSL
#define HN_CAUSTICS_GLSL
#if HN_WAVE_MESH > 0
    #include "/lib/swell.glsl"
#endif

// Fold two moving fields across each other to make broken caustic arcs.
float hnWaterFocus(vec2 p, float t) {
    vec2 q = p * 4.8;
    q += sin(q.yx * 0.81 + vec2(0.62, -0.76) * t);
    vec2 a = sin(q + vec2(0.93, -0.57) * t);
    vec2 b = sin(vec2(q.x + q.y, q.x - q.y) * 0.72 + vec2(-0.42, 0.59) * t);
    vec2 lines = abs(a + 0.74 * b);
    return 1.0 - smoothstep(0.025, 0.21, min(lines.x, lines.y));
}

// The same receiver grid and projection are used above and below water.
// A fixed oblique axis avoids sliding the whole field as the sun moves.
float hnReceiverLight(vec3 relative, float time) {
    vec3 point = hnEffectPos(relative);
    vec2 pattern = point.xz + point.y * vec2(0.39, -0.24);
    #if HN_WAVE_MESH > 0
        // Bend the projected network in phase with the long surface waves.
        float activeWave=(1.0-smoothstep(20.0,28.0,length(relative.xz)))
                        *hnSwellExposure(point.y);
        if(activeWave>0.0)
            pattern-=hnMeshWave(point.xz,time,rainStrength).xy*(0.87*activeWave);
    #endif
    float a = hnWaterFocus(pattern * 0.71, time * 0.83);
    float b = hnWaterFocus(pattern.yx * 0.55 + 4.6, -time * 0.46);
    return 0.80 * a + 0.54 * b + 0.64 * a * b - 0.32;
}

#endif
