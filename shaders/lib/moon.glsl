uniform int moonPhase;

// One displaced impact bowl per tile. Support stays wholly inside the tile,
// so a crater cannot be cut by the seam between two random centres.
vec2 hnCrater(vec2 p) {
    vec2 cell=floor(p);
    float seed=hnHash(cell+13.7);
    vec2 offset=vec2(hnHash(cell-7.0),hnHash(cell+9.9));
    vec2 q=fract(p)-0.5-0.38*(offset-0.5);
    float d=length(q)/(0.075+0.16*seed);
    float bowl=1.0-smoothstep(0.55,0.94,d);
    float rim=exp2(-48.0*(d-0.93)*(d-0.93));
    return vec2(rim-0.7*bowl,(rim-bowl)*q.x);
}

vec3 hnLunarRock(vec2 uv, float radius) {
    // Remap the bevel to a spherical lighting domain, preserving the
    // phase sequence even when the projected silhouette is square.
    vec2 p=uv*(radius/max(length(uv),0.0001));
    vec3 normal=vec3(p,sqrt(max(0.0,1.0-dot(p,p))));
    float angle=float(moonPhase)*0.7853981634;
    vec3 light=vec3(-sin(angle),0.0,cos(angle));
    vec2 rock=uv*vec2(2.24,2.13)+vec2(3.67,0.29);
    float mare=0.56*hnNoise(rock)+0.27*hnNoise(rock*2.44)+0.17*hnNoise(rock*6.8);
    float dark=smoothstep(0.40,0.57,mare);
    vec2 impacts=hnCrater(rock*1.42)+0.63*hnCrater(rock*3.7+12.7);
    float gray=1.05-0.55*dark+0.18*impacts.x+0.23*(hnNoise(rock*14.0)-0.5);
    float mu=dot(normal,light)+0.44*light.x*impacts.y;
    float direct=smoothstep(-0.016,0.052,mu)*(0.36+0.64*sqrt(max(mu,0.0)));
    vec3 earthshine=vec3(0.014,0.024,0.042)*(1.0-light.z);
    return gray*(vec3(0.99,1.23,1.62)*direct+earthshine);
}

vec4 hnOrb(vec3 ray, vec3 sun, float cosine, float dusk) {
    bool solar=cosine>0.0;
    vec3 axis=solar ? sun : -sun;
    vec3 right=abs(axis.z)<0.999 ? normalize(vec3(axis.y,-axis.x,0.0)) :
                                     normalize(vec3(axis.z,0.0,-axis.x));
    vec3 up=cross(axis,right);
    float size=solar ? 0.043 : 0.040;
#ifdef HN_ORB_SIZE
    size*=HN_ORB_SIZE;
#endif
    vec2 uv=vec2(dot(ray,right),dot(ray,up))/size;
#if HN_SKY_SHAPE == 1
    vec2 gap=abs(uv)-(1.0-HN_BEVEL);
    float radius=length(max(gap,0.0))+min(max(gap.x,gap.y),0.0)+1.0-HN_BEVEL;
#else
    float radius=length(uv);
#endif
    float footprint=clamp(0.98/(size*max(viewHeight,1.0)),0.005,0.08);
    float mask=1.0-smoothstep(1.0-footprint,1.0+footprint,radius);
    if (mask<=0.0) return vec4(0.0);
    if (!solar) return vec4(hnLunarRock(uv,radius),mask);
    vec3 hot=mix(vec3(9.0,7.6,5.15),vec3(8.7,4.05,1.05),dusk);
    float limb=sqrt(max(0.0,1.0-radius*radius));
    return vec4(hot*(0.53+0.47*limb),mask);
}
