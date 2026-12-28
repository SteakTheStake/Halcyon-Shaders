// Prefer explicit particle IDs. Older Iris builds supply no particle ID,
// so only recognize the three unmodified splash texels in Java 1.21.11.
// Test the original texture BEFORE tint. A blue potion tint is not water.
bool hnSplash(int kind,vec4 texel,vec4 vertex) {
    #ifdef IRIS_PARTICLE_PROPERTIES_SUPPORT
        return kind==201;
    #else
        if(texel.a<0.999 || min(vertex.r,min(vertex.g,vertex.b))<0.995) return false;
        ivec3 code=ivec3(texel.rgb*255.0+0.5);
        return code.b==204 && ((code.r==0 && code.g==54)
                           || (code.r==24 && code.g==72)
                           || (code.r==71 && code.g==106));
    #endif
}

// Keep the sprite's alpha silhouette and animation. Associated glints
// sample a continuous field at the same world grid centers as the water.
// No atlas offsets, so tiny sprites cannot pick up a neighboring tile.
float hnSplashGlint(float green,vec3 relative) {
    #if HN_SURFACE_GRID > 0
        vec3 point=hnEffectPos(relative);
        vec2 samplePos=point.xz+point.y*vec2(0.68,-1.21);
        float glint=hnNoise(samplePos*6.5+vec2(-0.45,0.19)*frameTimeCounter);
        return smoothstep(0.23,0.78,glint);
    #else
        return smoothstep(0.18,0.46,green);
    #endif
}
