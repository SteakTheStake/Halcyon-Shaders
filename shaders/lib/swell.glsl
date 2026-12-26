#ifndef HN_SWELL_GLSL
#define HN_SWELL_GLSL

// Use sea level as a broad fetch estimate. Mountain lakes and elevated
// pools retain wind texture without taking on a deep ocean's full heave.
float hnSwellExposure(float altitude) {
    return smoothstep(38.0,61.0,altitude)*(1.0-0.86*smoothstep(64.0,81.0,altitude));
}

// A long wind sea meets oblique swell and a shorter counter-swell.
// Distinct group velocities slowly bend and bunch the breaking fronts.
// All slopes are analytic derivatives in the undeformed horizontal plane.
float hnSwellGain(float weather) {
    float wind=HN_WAVE_STRENGTH;
    float mesh=HN_WAVE_MESH==0 ? 1.0 : float(HN_WAVE_MESH)*0.01;
    float drive=mesh*wind*(1.0+0.58*clamp(weather,0.0,1.0));
    float extra=max(drive-1.0,0.0);
    return min(drive,1.0)+extra/(1.0+1.35*extra);
}

vec3 hnMeshWave(vec2 world, float time, float weather, out vec2 shift, out mat2 shear) {
    const vec2 a=vec2(0.354,0.159), b=vec2(0.468,-0.303);
    const vec2 c=vec2(-0.296,0.667), d=vec2(0.851,0.454);
    const vec2 longBend=vec2(0.072,-0.149), shortBend=vec2(0.21,0.086);
    vec2 envelope=vec2(dot(world,longBend),dot(world,shortBend))-vec2(0.328,0.591)*time;
    const vec4 bendA=vec4(0.82,0.43,-0.57,0.74), bendB=vec4(0.22,-0.49,0.63,-0.55);
    vec4 phase=vec4(dot(world,a),dot(world,b),dot(world,c),dot(world,d))
              +vec4(0.0,1.37,2.93,4.53)-vec4(1.47,1.79,2.12,2.45)*time
              +bendA*sin(envelope.x)+bendB*sin(envelope.y);
    vec4 amplitude=hnSwellGain(weather)*vec4(0.347,0.228,0.157,0.102);
    vec4 s=sin(phase), r=amplitude*cos(phase);
    // A zero-mean second harmonic narrows the crests and opens the troughs.
    vec4 height=amplitude*(s+0.16*(2.0*s*s-1.0));
    vec4 rates=r*(1.0+0.64*s);
    vec2 ga=longBend*cos(envelope.x), gb=shortBend*cos(envelope.y);
    vec2 ka=a+bendA.x*ga+bendB.x*gb, kb=b+bendA.y*ga+bendB.y*gb;
    vec2 kc=c+bendA.z*ga+bendB.z*gb, kd=d+bendA.w*ga+bendB.w*gb;
    // Limit only horizontal orbit so adjacent one-block triangles stay ordered.
    vec2 da=0.22*normalize(a), db=0.22*normalize(b);
    vec2 dc=0.22*normalize(c), dd=0.22*normalize(d);
    shift=da*r.x+db*r.y+dc*r.z+dd*r.w;
    vec4 heave=amplitude*s;
    shear=-heave.x*outerProduct(da,ka)-heave.y*outerProduct(db,kb)
          -heave.z*outerProduct(dc,kc)-heave.w*outerProduct(dd,kd);
    return vec3(rates.x*ka+rates.y*kb+rates.z*kc+rates.w*kd,dot(height,vec4(1.0)));
}

vec3 hnMeshWave(vec2 world, float time, float weather) {
    vec2 shift;
    mat2 shear;
    return hnMeshWave(world,time,weather,shift,shear);
}

vec3 hnMeshDisplacement(vec2 world, float time, float weather, float weight, out vec2 slope) {
    vec2 shift;
    mat2 shear;
    vec3 wave=hnMeshWave(world,time,weather,shift,shear)*weight;
    mat2 jacobian=mat2(1.0)+weight*shear;
    slope=transpose(inverse(jacobian))*wave.xy;
    return vec3(shift.x*weight,wave.z,shift.y*weight);
}
#endif
