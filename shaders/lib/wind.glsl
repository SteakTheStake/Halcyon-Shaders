#ifndef HN_WIND_GLSL
#define HN_WIND_GLSL
// Unit direction of cloud motion. Closes over the frameTimeCounter wrap.
vec2 hnWind(float time) {
    float phase=time*0.001745329252;
    return vec2(sin(phase),-cos(phase));
}
#endif
