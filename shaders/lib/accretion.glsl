// The approaching side of the disk is hotter and brighter. Advect the
// filaments in two radial bands with closed periods, without an atan seam.
vec4 hnAccretion(vec2 disk, float time, float footprint) {
    float r=length(disk);
    if (r>4.70 || r<1.28) return vec4(0.0);
    vec2 u=disk/r;
    float t=mod(time,3600.0)*(6.2831853/3600.0);
    float a=1.6*r-39.0*t;
    float b=2.5*r-81.0*t;
    vec2 flow=mat2(cos(a),sin(a),-sin(a),cos(a))*u;
    vec2 shear=mat2(cos(b),sin(b),-sin(b),cos(b))*u;
    float warp=hnNoise(flow*3.0+r*4.0);
    float lane=hnNoise(shear*5.0+r*13.0+1.8*warp);
    float line=sin(79.0*r+4.0*lane+3.4*warp)*exp2(-870.0*footprint*footprint);
    float structure=0.42+0.46*warp+0.52*lane+0.24*line;
    float doppler=clamp(0.47-0.57*u.x,0.0,1.0);
    float heat=exp(-0.87*(r-1.28));
    float alpha=smoothstep(1.28,1.65,r)*(1.0-smoothstep(2.9,4.70,r));
    vec3 gas=mix(vec3(1.04,0.12,0.043),vec3(1.6,0.70,0.27),heat);
    gas=mix(gas,vec3(1.2,1.23,1.70),doppler*doppler*heat);
    gas*=structure*heat*(0.83+3.6*doppler*doppler);
    return vec4(gas*alpha,alpha*min(0.96,structure));
}

// Tangent-plane thin lens with a stylized secondary disk image. Use the
// very same impact radius for shadow, photon ring and light deflection.
vec3 hnBlackHole(vec3 ray, vec3 axis, float time, float pixel) {
    vec3 right=normalize(cross(axis,vec3(0.0,1.0,0.0)));
    vec3 up=cross(right,axis);
    vec2 uv=vec2(dot(ray,right),dot(ray,up))/dot(ray,axis);
    float scale=0.106;
    mat2 tilt=mat2(0.970143,-0.242536,0.242536,0.970143);
    vec2 p=tilt*uv/scale;
    if (dot(p,p)>33.0625) return hnDeepSky(ray,pixel);
    float r=hnOrbit(p);
    float w=clamp(pixel/scale,0.004,0.18);
    float visible=smoothstep(1.0-w,1.0+w,r);
    vec3 color=vec3(0.00012,0.00007,0.00031);
    if (visible>0.0) {
        float fade=1.0-smoothstep(3.45,5.26,length(p));
        float power=fade*3.05/max(0.88,r*r);
        vec3 source=normalize(axis+(right*uv.x+up*uv.y)*(1.0-power));
        color=mix(color,hnDeepSky(source,pixel*(1.0+power)),visible);
        // Broad far image above, compressed secondary image underneath.
        float k=(p.y>0.0 ? 0.83 : 1.48);
        float stretch=(p.y>0.0 ? 5.1 : 13.0);
        vec2 back=vec2(p.x*k,abs(p.y)*stretch*(1.0-1.02/max(r*r,0.88)));
        vec4 arc=hnAccretion(back,time,w*stretch*0.69);
        float reach=smoothstep(0.0,0.36,abs(p.y))*visible;
        if (p.y<0.0) reach*=0.44;
        color+=reach*(arc.rgb-arc.a*color);
        float delta=abs(r-1.018);
        float ring=exp2(-delta/max(0.013,w*0.52))*min(1.0,0.028/w);
        color+=vec3(1.84,0.84,0.38)*(ring+0.15*exp2(-15.0*delta))*visible;
    }
    // The foreground crosses the silhouette only on the near side.
    vec2 plane=vec2(p.x,p.y*5.1);
    vec4 disk=hnAccretion(plane,time,w*2.5);
    float crossfade=mix(0.08,0.29,visible);
    float front=1.0-smoothstep(-0.08,crossfade,p.y);
    return color+front*(disk.rgb-color*disk.a);
}
