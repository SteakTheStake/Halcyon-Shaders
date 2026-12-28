float hnMeterEV(float center, float field) {
    float luminance = max(0.025,0.72*center+0.28*field);
    return clamp(0.65*log2(0.39/luminance),-1.25,1.00);
}

// Use the existing meter, including the exposure history when Adaptive
// is selected. The eye-light channel measures open sky even at midnight,
// so estimate its available light from the actual solar elevation.
float hnRodAdaptation(float meterEV) {
    #if HN_FILM == 1 && HN_SCOTOPIC == 1 && HN_DIAGNOSTIC == 0 && defined HN_OVERWORLD
        #if HN_METER == 1 || HN_METER == 3
            float dark=smoothstep(0.10,0.94,meterEV);
        #else
            vec2 eye=clamp(vec2(eyeBrightnessSmooth)/240.0,0.0,1.0);
            float sky=eye.y*smoothstep(-0.18,0.16,hnSunWorld().y);
            float dark=1.0-smoothstep(0.14,0.91,max(eye.x,sky));
        #endif
        return dark*(1.0-clamp(nightVision,0.0,1.0));
    #else
        return 0.0;
    #endif
}

// Approximate the Purkinje shift in linear RGB. Rods favor blue-green
// surfaces. The neutral component reduces saturation and vanishes at
// actual black. Bright lights and luminous red embers keep their hue.
vec3 hnRodResponse(vec3 scene,float adaptation) {
    float peak=max(scene.r,max(scene.g,scene.b));
    float weight=0.57*adaptation*(1.0-smoothstep(0.009,0.105,peak));
    float rod=min(dot(scene,vec3(0.048,0.714,0.238)),1.68*hnLuma(scene));
    return mix(scene,rod*vec3(0.84,1.035,1.16),weight);
}

float hnFilmGrain(vec2 pixel,float tick) {
    // A shared luminance grain avoids colored sparks. The second scale
    // groups a fraction of the grain into larger clumps on older stock.
    vec2 seed=fract(tick*vec2(0.75487767,0.56984029))*163.0;
    float fine=hnHash(pixel+seed)-0.5;
    float cluster=hnHash(floor(pixel*0.5)+seed.yx+34.17)-0.5;
    #if HN_LENS_STYLE == 2
        return fine*0.88+cluster*0.55;
    #else
        return fine*0.97+cluster*0.24;
    #endif
}

vec3 hnPrint(vec3 scene,vec2 uv,float tick,float meterEV) {
    float ev=HN_EXPOSURE+meterEV;
    #if HN_METER == 0 && defined HN_OVERWORLD
        // Adapt slowly using the filtered light at the eye. The limited
        // range preserves the distinction between a cave and daylight.
        float adapted=clamp(float(max(eyeBrightnessSmooth.y,eyeBrightnessSmooth.x))/240.0,0.0,1.0);
        ev+=0.53*(1.0-adapted)-0.14*adapted;
    #endif
    #if HN_FILM == 1 && HN_SCOTOPIC == 1 && HN_DIAGNOSTIC == 0 && defined HN_OVERWORLD
        scene=hnRodResponse(max(scene,vec3(0.0)),hnRodAdaptation(meterEV));
    #endif
    vec3 c=clamp(scene*exp2(ev),0.0,512.0);
    // Style is a scene-linear treatment before the selected film stock.
    #if HN_STYLE > 0 && HN_DIAGNOSTIC == 0
        float level=hnLuma(c);
        float day=smoothstep(0.045,0.83,level);
        float preserve=1.0-smoothstep(1.3,3.5,level);
        #if HN_STYLE == 1
            vec3 look=mix(c,vec3(level),0.085)*mix(vec3(1.055),vec3(0.98),day);
        #elif HN_STYLE == 2
            vec3 look=mix(c,vec3(level),0.16)*mix(vec3(0.60,0.81,1.08),vec3(1.03,0.98,0.94),day);
        #else
            vec3 look=c*mix(vec3(0.93,0.96,1.08),vec3(1.23,1.055,0.77),sqrt(day));
        #endif
        c=mix(c,look,preserve);
    #endif
    float y=hnLuma(c);
    #if HN_FILM == 1 && HN_STOCK == 1
        // Keep neutral highlights neutral. Bring the most saturated
        // midtones in first and spare intense self-luminous colors.
        float peak=max(c.r,max(c.g,c.b));
        float purity=(peak-min(c.r,min(c.g,c.b)))/max(0.001,peak);
        float dye=0.062+0.104*smoothstep(0.33,0.94,purity);
        c=mix(c,vec3(y),dye*(1.0-smoothstep(1.0,3.2,peak)));
        vec3 balance=mix(vec3(0.961,1.006,1.048),vec3(1.044,1.006,0.951),smoothstep(0.04,0.72,y));
        c*=mix(balance,vec3(1.0),smoothstep(0.88,2.7,y));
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
        float density=clamp(hnLuma(c),0.0,1.0);
        float midtone=sqrt(max(0.0,4.0*density*(1.0-density)));
        c+=hnFilmGrain(floor(uv),tick)*HN_GRAIN*(0.015+0.106*midtone);
    }
    // One output code of triangular, frame-stable dither suppresses visible
    // steps even with film grain disabled. Apply it after the display curve.
    vec2 pixel=floor(uv);
    float dither=hnHash(pixel+vec2(23.1,71.2))-hnHash(pixel+vec2(97.9,17.6));
    return clamp(c+dither/255.0,0.0,1.0);
}
