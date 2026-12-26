// Distances to two adjacent cooling plates. Their difference vanishes
// along the whole fracture network, including three-way junctions.
float hnFracture(vec2 uv,float footprint) {
    vec2 origin=floor(uv), f=fract(uv);
    float first=8.0,second=8.0;
    for(int y=-1;y<=1;++y) for(int x=-1;x<=1;++x) {
        vec2 cell=vec2(x,y);
        vec2 seed=origin+cell;
        vec2 jitter=vec2(hnHash(seed),hnHash(seed+vec2(13.3,-7.9)));
        vec2 d=cell+0.18+0.64*jitter-f;
        float r=dot(d,d);
        second=min(second,max(first,r));
        first=min(first,r);
    }
    float edge=sqrt(second)-sqrt(first);
    float width=0.10+min(0.32,footprint);
    return (1.0-smoothstep(0.0,width,edge))*0.10/width;
}

// Returns scene-linear emission and leaves only reflected pigment in base.
// Evaluate derivatives before material branches or alpha testing.
vec3 hnLava(inout vec3 base,vec3 relative,vec3 face,float footprint,float time,bool solid) {
    #if HN_LAVA_DETAIL == 0
        float heat=smoothstep(0.06,0.68,base.g+0.16*base.r);
        return base*(1.25+3.2*heat)*HN_LAVA_INTENSITY;
    #else
        vec3 p=hnEffectPos(relative);
        vec3 pigment=max(base,vec3(0.0));
        float peak=max(max(pigment.r,pigment.g),pigment.b);
        vec3 dye=pigment/max(peak,0.001);
        // Keep cold or custom coloured resource packs in their own hue.
        float ember=smoothstep(0.08,0.48,dye.r-dye.b);
        float fine=1.0-smoothstep(0.04,0.26,footprint);
        float near=1.0-smoothstep(0.17,1.25,footprint);
        float heat;
        if(solid) {
            // Solid rock never uses the flowing clock. Its cracks stay
            // fixed against the exposed face even as the player moves.
            vec2 uv=abs(face.y)>0.5 ? p.xz : vec2(abs(face.x)>0.5 ? p.z : p.x,p.y);
            vec2 seam=uv*2.83+vec2(0.23,0.62);
            seam+=0.36*(hnNoise(seam*1.8)-0.5);
            float fissure=hnFracture(seam,footprint*2.83);
            float hotTexel=smoothstep(0.10,0.62,peak);
            heat=mix(0.23,mix(0.55*hotTexel,1.0,fissure),near);
            base*=0.30;
        } else {
            // Advection uses the tangent component of gravity on sloping
            // tops. Adding time to height moves wall details downwards.
            bool fall=abs(face.y)<0.54;
            vec2 gravity=face.y*face.xz;
            vec2 uv=fall ? vec2(p.x+p.z,0.32*(p.y+1.36*time))
                         : p.xz-clamp(gravity*3.6,vec2(-1.0),vec2(1.0))*time*0.79;
            vec2 drift=time*vec2(0.047,-0.026);
            vec2 curl=vec2(hnNoise(uv*0.43+drift),hnNoise(uv*0.43-drift+12.4))-0.5;
            vec2 q=uv+curl*1.22;
            vec2 fold=vec2(hnNoise(q*1.28+drift),hnNoise(q*1.34-drift+5.7))-0.5;
            q+=0.54*fold;
            float pool=hnNoise(q*0.64-drift);
            float threads=hnNoise(q*3.38+drift);
            float tear=0.0;
            #if HN_LAVA_DETAIL >= 2
                q+=0.092*fine*(hnNoise(q*6.9)-0.5);
                tear=hnFracture(q*1.07,footprint)*near;
            #endif
            float field=0.63*pool+0.22*threads+0.15*(fold.x+0.5);
            float plate=smoothstep(0.31,0.63,field);
            float stirred=0.012+0.75*plate+0.21*threads;
            heat=mix(0.56,stirred,near);
            heat+=tear*(1.0-heat)*(0.50+0.42*pool);
            if(fall) heat=0.24+0.76*heat;
            base*=0.031;
        }
        // Cool margins remain red through the camera shoulder. Only
        // freshly exposed cores reach yellow, with a narrow hot shoulder.
        float exposed=heat*heat;
        vec3 thermal=vec3(1.0,0.028+0.235*exposed,0.002+0.022*exposed*exposed);
        vec3 hue=mix(dye,mix(thermal,dye,0.16),ember);
        float energy=solid ? (0.24+0.76*peak)*3.0 : (0.47+0.53*peak)*6.6;
        return hue*(energy*exposed*HN_LAVA_INTENSITY);
    #endif
}
