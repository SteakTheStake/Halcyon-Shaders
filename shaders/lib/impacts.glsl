#ifndef HN_IMPACTS_GLSL
#define HN_IMPACTS_GLSL

// The radial derivative of a moving bell-shaped crest. Both displacement
// and velocity die out before the front reaches its cell boundary. Choose
// a fresh center at each impact while the previous wave has zero energy.
vec3 hnDropLayer(vec2 cell,float t,float width) {
    vec2 id=floor(cell);
    float clock=t+hnHash(id);
    float age=fract(clock);
    vec2 seed=id+floor(clock)*vec2(3.71,1.93);
    vec2 jitter=vec2(hnHash(seed+4.1),hnHash(seed.yx-1.7));
    vec2 center=0.34+0.32*jitter;
    // Wind carries the expanding ring only a small way downwind.
    vec2 rel=fract(cell)-center-vec2(0.021,-0.009)*age;
    float d=length(rel);
    float radius=0.018+mix(0.22,0.27,jitter.x)*age;
    float r=(d-radius)/width;
    float pulse=r*exp(-r*r);
    float decay=smoothstep(0.0,0.09,age)*(1.0-smoothstep(0.16,1.0,age));
    float window=1.0-smoothstep(0.268,0.318,d);
    vec2 direction=rel/max(d,0.009);

    // The first rebound throws a broken crown slightly ahead of the
    // crest. Rotate the lobes per impact and let them collapse while
    // the much fainter outer wave is still propagating.
    float spray=0.0;
    if(age<0.46 && d<0.24) {
        vec2 axis=jitter-0.5;
        axis*=inversesqrt(max(0.0001,dot(axis,axis)));
        float c=dot(direction,axis);
        float s=dot(direction,vec2(-axis.y,axis.x));
        float lobes=c*(4.0*c*c-3.0)+0.46*s;
        float scatter=smoothstep(-0.35,0.79,lobes);
        float rim=abs(d-radius-0.012-0.014*scatter);
        float shape=1.0-smoothstep(0.18*width,0.78*width,rim);
        spray=shape*scatter*smoothstep(0.0,0.07,age)
              *(1.0-smoothstep(0.13,0.46,age))*mix(0.49,0.87,jitter.y);
    }
    return vec3(direction*(pulse*decay*window),spray);
}

vec2 hnDrop(vec2 cell,float t,float width) {
    return hnDropLayer(cell,t,width).xy;
}

// Incoming coordinates are already aligned to the selected material grid.
// Fade unresolved impacts instead of adding noisy specular peaks at distance.
vec2 hnRainImpact(vec2 p,float time,float footprint,out float flecks) {
    flecks=0.0;
    float visible=1.0-smoothstep(0.035,0.135,footprint);
    if(visible<=0.0) return vec2(0.0);
    float width=0.042+0.22*footprint;
    vec3 front=hnDropLayer(p,time*1.28,width);
    vec3 back=hnDropLayer(p*0.83+vec2(0.47,0.63),time*1.62+0.31,width);
    flecks=max(front.z,0.86*back.z)*visible;
    return (front.xy+0.86*back.xy)*(0.26*visible);
}

// Wet stone takes the wave slope without retaining any water foam.
vec2 hnRainSlope(vec2 p,float time,float footprint) {
    float unused;
    return hnRainImpact(p,time,footprint,unused);
}

#endif
