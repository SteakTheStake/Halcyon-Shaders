float hnMeterEV(float center, float field) {
    float luminance = max(0.025,0.72*center+0.28*field);
    return clamp(0.65*log2(0.39/luminance),-1.25,1.00);
}

vec3 hnPrint(vec3 scene,vec2 uv,float tick,float meterEV) {
    float ev=HN_EXPOSURE+meterEV;
    #if HN_METER == 0 && defined HN_OVERWORLD
        // Adapt slowly using the filtered light at the eye. The limited
        // range preserves the distinction between a cave and daylight.
        float adapted=clamp(float(max(eyeBrightnessSmooth.y,eyeBrightnessSmooth.x))/240.0,0.0,1.0);
        ev+=0.53*(1.0-adapted)-0.14*adapted;
    #endif
    vec3 c=clamp(scene*exp2(ev),0.0,512.0);
    float y=hnLuma(c);
    #if HN_FILM == 1 && HN_STOCK == 1
        c=mix(vec3(y),c,1.028);
        c*=mix(vec3(0.944,1.018,1.086),vec3(1.076,1.012,0.924),smoothstep(0.06,0.90,y));
    #elif HN_FILM == 1 && HN_STOCK == 2
        c*=mix(vec3(0.76,0.94,1.19),vec3(1.12,0.96,0.83),smoothstep(0.14,1.18,y));
    #elif HN_FILM == 1 && HN_STOCK == 3
        c=vec3(y);
    #endif
    c=max(c,vec3(0.0));
    // Blend a luminance-preserving shoulder with per-channel rolloff.
    // As light grows intense, highlights approach white gradually.
    float lum=hnLuma(c);
    vec3 shoulder=c*(1.28*c+0.206)/(c*(1.28*c+0.83)+0.192);
    vec3 chroma=c*(1.28*lum+0.206)/(lum*(1.28*lum+0.83)+0.192);
    c=mix(shoulder,chroma,0.29/(1.0+lum));
    c=mix(12.92*c,1.055*pow(c,vec3(1.0/2.4))-0.055,step(vec3(0.0031308),c));
    if (HN_FILM == 1 && HN_GRAIN > 0.0) {
        float grain=hnHash(uv+fract(tick*0.754877)*163.0)-0.5;
        c+=grain*HN_GRAIN*(0.031+0.12*sqrt(clamp(hnLuma(c),0.0,1.0)));
    }
    // One output code of triangular, frame-stable dither suppresses visible
    // steps even with film grain disabled. Apply it after the display curve.
    vec2 pixel=floor(uv);
    float dither=hnHash(pixel+vec2(23.1,71.2))-hnHash(pixel+vec2(97.9,17.6));
    return clamp(c+dither/255.0,0.0,1.0);
}
