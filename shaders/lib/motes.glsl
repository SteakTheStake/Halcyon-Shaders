// World-space cells contain drifting particles. Traverse only the cells in
// front of the first opaque or translucent hit. Keep each center inside its
// moving cell so a slow camera turn never changes the random seed.
vec3 hnAirParticles(vec3 rgb,vec3 ray,float distanceToHit,vec3 sun) {
    if(distanceToHit<0.36 || isEyeInWater!=0 || blindness>0.8) return rgb;
    float t=frameTimeCounter;
    float day=hnDay(sun);
    float sky=smoothstep(5.0,180.0,float(eyeBrightnessSmooth.y));
    float lamp=smoothstep(8.0,185.0,float(eyeBrightnessSmooth.x));
    float forest=0.0,dust=0.0,night=0.0;
    vec3 drift=vec3(0.0);
    float rate=0.001745329252*t;
    #ifdef HN_OVERWORLD
        #if HN_BIOME_AIR == 1
            forest=min(1.0,hnPineAir+hnMarshAir);
            dust=hnDustAir;
        #endif
        night=forest*sky*(1.0-smoothstep(-0.16,0.11,sun.y));
        float strength=(1.0-rainStrength)*max(max((0.28+0.72*forest)*sky*day,night),dust*sky);
        #if HN_CAVERNS == 1
            strength=max(strength,lamp*(1.0-sky));
        #endif
        if(strength<0.04) return rgb;
        drift=vec3(76.0*cos(rate),0.0,76.0*sin(rate))*(1.0+1.9*dust);
    #else
        float strength=0.32+0.68*lamp;
        drift=vec3(19.0*cos(rate*3.0),-t*0.8,19.0*sin(rate*3.0));
    #endif
    const float span=1.8;
    vec3 origin=(cameraPosition+drift)/span;
    vec3 id=floor(origin);
    vec3 dir=mix(vec3(-1.0),vec3(1.0),greaterThanEqual(ray,vec3(0)));
    vec3 stride=1.0/max(abs(ray),vec3(0.00001));
    vec3 next=(0.5+dir*(id+0.5-origin))*stride;
    const int budget=HN_MOTES==2 ? 10 : 6;
    float range=float(budget)*span*0.55;
    float limit=min(range,distanceToHit);
    #if HN_MOTES == 1
        // The starting cell is uniform across the image. Away from a
        // periodic seam, all six steps share one integer tile origin.
        const vec3 period=vec3(2048,1600,2048);
        vec3 firstCell=mod(id,period);
        vec3 tileOrigin=id-firstCell;
        bool seam=any(lessThan(min(firstCell,period-firstCell),vec3(float(budget))));
    #endif
    for(int i=0;i<budget;i++) {
        // Periodic hash avoids the position jump at the end of the timer.
        #if HN_MOTES == 1
            vec3 cell=seam ? mod(id,period) : id-tileOrigin;
        #else
            vec3 cell=mod(id,vec3(2048,1600,2048));
        #endif
        vec3 random=fract(cell*vec3(0.1373,0.1739,0.1137));
        random+=dot(random,random.yzx+13.17);
        random=fract((random.xxy+random.yzz)*random.zyx);
        float seed=random.x;
        vec3 center=id+0.23+0.54*random-origin;
        #ifdef HN_OVERWORLD
            bool leaf=forest>0.18 && seed<0.125 && day>0.35 && sky>0.1;
        #else
            const bool leaf=false;
        #endif
        #if HN_MOTES == 1
            // Work in cells. The center can move by at most
            // length(vec3(0.117,0.132,0.117)) = 0.212. Include the outer
            // halo sqrt(0.016)/1.8 = 0.0703, then round the bound up.
            // A falling leaf follows a longer vertical path.
            float along=dot(ray,center);
            bool candidate=leaf || dot(center,center)-along*along<=0.081;
        #else
            const bool candidate=true;
        #endif
        if(candidate) {
            float phase=seed*6.2831853;
            float spin=phase+rate*711.0;
            center.xz+=vec2(sin(spin),cos(spin*2.0))*0.117;
            center.y+=0.132*sin(phase+rate*424.0);
            #ifdef HN_OVERWORLD
                bool insect=!leaf && night>0.02 && seed>0.44;
                float life=1.0;
                if(leaf) {
                    float fall=fract(t*0.19+random.z);
                    center.y= id.y-origin.y+0.89-0.78*fall;
                    life=smoothstep(0.0,0.14,min(fall,1.0-fall));
                }
            #endif
            center*=span;
            float z=dot(ray,center);
            vec3 delta=center-z*ray;
            float r2=dot(delta,delta);
            if(r2<0.016 && z>0.25 && z<limit) {
                float fade=strength*smoothstep(0.25,0.92,z)*(1.0-smoothstep(range*0.60,range,z))
                          *smoothstep(0.0,0.15,distanceToHit-z);
                float radius=0.005+0.005*random.y;
                #ifdef HN_OVERWORLD
                    if(leaf) {
                        vec3 axis=vec3(cos(spin),0.36,sin(spin));
                        vec3 minor=cross(ray,axis);
                        minor*=inversesqrt(max(0.003,dot(minor,minor)));
                        float alongLeaf=dot(delta,cross(minor,ray))/0.044;
                        float curl=sin(2.0*spin+phase);
                        float side=dot(delta,minor)/(0.013+0.007*curl)+0.23*alongLeaf*alongLeaf;
                        float width=1.0-abs(alongLeaf)*(0.78+0.22*alongLeaf);
                        width+=0.059*sin(27.0*alongLeaf+random.x);
                        float edge=abs(side)-width;
                        float leafMask=(1.0-smoothstep(-0.12,0.12,edge))*(1.0-smoothstep(0.84,1.0,abs(alongLeaf)));
                        vec3 pigment=mix(vec3(0.082,0.075,0.025),vec3(0.38,0.153,0.035),random.z);
                        pigment*=0.91+0.23*curl+0.18*clamp(5.0*side,-1.0,1.0)+0.24*exp(-abs(side)*15.0);
                        rgb=mix(rgb,pigment,fade*life*leafMask*forest);
                    } else if(insect) {
                        float pulse=smoothstep(0.22,0.96,sin(phase+rate*(1000.0+floor(random.z*970.0))));
                        float shape=exp2(-r2*5400.0)+0.022*exp2(-r2*360.0);
                        rgb+=vec3(2.38,3.51,0.44)*pulse*fade*night*shape;
                    } else {
                        float shine=0.19+1.85*pow(max(dot(ray,sun),0.0),6.0);
                        vec3 tint=mix(vec3(0.64,0.54,0.40),vec3(1.18,0.77,0.26),sky);
                        rgb+=tint*(shine*exp2(-r2/(radius*radius))*fade);
                    }
                #else
                    float heat=smoothstep(0.33,0.87,seed)*lamp;
                    float core=exp2(-r2*4400.0);
                    vec3 ember=mix(vec3(0.55,0.028,0.002),vec3(3.4,1.24,0.06),heat);
                    rgb+=ember*(heat*fade*(core+0.048*exp2(-r2*320.0)));
                    rgb=mix(rgb,vec3(0.074,0.064,0.051),0.63*fade*core*(1.0-heat));
                #endif
            }
        }
        float entry=min(next.x,min(next.y,next.z));
        if(entry*span>=limit) break;
        vec3 go=step(next,vec3(entry));
        id+=go*dir;
        next+=go*stride;
    }
    return rgb;
}
