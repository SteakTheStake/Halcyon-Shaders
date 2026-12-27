#ifndef HN_TRANSMISSION_GLSL
#define HN_TRANSMISSION_GLSL
// Input is linear atlas colour. Preserve the dye's hue and let a dark
// pane absorb more than a pale one. Transparent texels are handled first.
vec3 hnPaneTint(vec3 dye,float alpha) {
    float peak=max(dye.r,max(dye.g,dye.b));
    vec3 hue=dye/max(0.042,peak);
    vec3 pass=vec3(0.026)+hue*(0.37+0.55*sqrt(peak));
    return mix(vec3(1.0),pass,smoothstep(0.0,0.23,alpha))*(1.0-0.35*alpha);
}

// Thin tissue is a weak diffuse filter. Keep pink and golden leaves
// distinct from green ones, even when their atlas luminance is similar.
vec3 hnLeafTint(vec3 pigment) {
    return sqrt(max(vec3(0.0),pigment))*vec3(0.166,0.206,0.104);
}

// The same block phase drives the visible flame and the light it casts.
// Integer harmonics of an eight-second period meet at the clock wrap.
float hnFlamePulse(vec3 block,float seconds,bool candle) {
    vec3 local=mod(floor(block),256.0);
    float phase=6.2831853*fract(dot(local,vec3(0.3237,0.7341,0.1451)));
    float t=6.2831853*fract(seconds*0.125);
    float wave=0.54*sin(7.0*t+phase)+0.29*sin(13.0*t-2.0*phase)
              +0.17*sin(21.0*t+3.0*phase);
    return 1.0+wave*(candle ? 0.115 : 0.075);
}
#endif
