// The difference between distances to two cooling plates vanishes along
// their shared fracture. Use the unfiltered gap for both bright cores and
// cooler margins so a broad seam never develops a second bright outline.
float hnPlateGap(vec2 uv) {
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
    return sqrt(second)-sqrt(first);
}

float hnFracture(vec2 uv,float footprint) {
    float width=0.10+min(0.32,footprint);
    return (1.0-smoothstep(0.0,width,hnPlateGap(uv)))*0.10/width;
}

#if HN_LAVA_DETAIL > 0
// Deform the skin away from each gas pocket, then split the stretched rim.
// Each site cools back to zero before its next cycle. Support stays inside
// the cell even with the off-centre seed, so neighbouring clocks never meet.
float hnLavaVent(inout vec2 q,float t,float grit,float filterWidth) {
    vec2 field=mat2(0.47,0.225,-0.225,0.47)*q;
    vec2 cell=floor(field);
    float seed=hnHash(cell+3.4);
    vec2 offset=fract(field)-0.5+vec2(seed-0.5,hnHash(cell-7.3)-0.5)*0.28;
    float age=fract(t*(0.207+0.156*seed)+hnHash(cell+1.9));
    float grow=smoothstep(0.0,0.60,age);
    float release=grow*(1.0-smoothstep(0.55,1.0,age));
    float radius=(0.061+0.149*grow)*(0.51+0.49*seed);
    float d=length(offset)*(1.0+0.28*(grit-0.5));
    float skirt=1.0-smoothstep(0.05,0.31,d);
    q-=vec2(0.91*offset.x+0.44*offset.y,0.91*offset.y-0.44*offset.x)*(skirt*release);
    float rim=abs(d-radius);
    float width=0.029+0.39*filterWidth;
    float split=(1.0-smoothstep(0.0,width,rim))*0.029/width;
    float melt=1.0-smoothstep(0.028,radius+0.023,d);
    return release*skirt*min(1.0,0.44*melt+split*1.57)*smoothstep(0.11,0.48,seed);
}

// Heat, mineral roughness and fresh melt. Keep the folds in the same
// material coordinates as the cooling skin on both streams and lakes.
vec3 hnLiquidHeat(vec2 uv,bool fall,float t,float footprint,float fine,float micro) {
    vec2 drift=t*(fall ? vec2(0.018,-0.010) : vec2(0.086,-0.061));
    vec2 roll=vec2(hnNoise(uv*0.51+drift),hnNoise(uv*0.48-drift+8.17))-0.5;
    vec2 q=uv+roll*(fall ? vec2(0.30,0.49) : vec2(1.19,1.07));
    vec2 shear=vec2(hnNoise(q*1.42-drift),hnNoise(q*1.57+drift+4.21))-0.5;
    q+=shear*(fall ? vec2(0.083,0.21) : vec2(0.32,0.34));
    float strain=hnNoise(q*2.42+drift);
    float ridge=fall ? 0.0 : hnLavaVent(q,t,strain,footprint);
    float feed=hnNoise(q*0.75-drift);
    float grit=mix(0.5,hnNoise(q*6.91+drift*0.34),fine);
    vec2 rock=mat2(0.79,0.61,-0.61,0.79)*q;
    float flake=mix(0.5,hnNoise(rock*14.72+vec2(grit,strain)),micro);
    float chip=mix(0.5,hnNoise(rock*32.19+vec2(strain,flake)),micro);
    float tear=(chip+flake-1.0)*micro;
    float wear=0.32*grit+0.21*strain+0.28*flake+0.19*chip;
    ridge*=0.84+0.22*(grit-0.5)+0.38*tear;
    float exposed;
    if(fall) {
        // Fast molten ropes separated by cooler, torn ribbons. The outside
        // cords carry longer streaks than the clumps convected between them.
        vec2 strandUV=vec2(q.x+0.071*(grit-0.5),q.y);
        float cord=hnNoise(strandUV*vec2(3.17,0.60)+1.72);
        float thread=hnNoise(strandUV*vec2(11.43,1.28)-drift);
        float cut=smoothstep(0.52,0.79,0.60*strain+0.40*grit);
        float rope=hnNoise(strandUV*vec2(32.2,4.12)+vec2(thread,grit));
        float flow=0.42*cord+0.12*feed+0.26*strain+0.20*mix(0.5,thread,fine)-0.26*cut;
        flow+=0.17*micro*(rope-0.5)+0.117*tear;
        float sheet=smoothstep(0.22,0.66,flow);
        float hot=smoothstep(0.48,0.82,cord+0.18*(thread-0.5));
        float coal=smoothstep(0.66,0.87,wear+0.083*tear)*cut;
        exposed=(0.064+0.71*sheet+0.195*hot)*(1.0-0.83*coal);
        #if HN_LAVA_DETAIL >= 2
            float spatter=smoothstep(0.53,0.87,chip*0.62+grit*0.38);
            exposed+=micro*spatter*(hot-0.61)*0.41;
        #endif
    } else {
        // Wide upwellings survive at medium distance. Rafts slide and
        // crumple over them. Filter the narrow veins by projected width.
        float stress=0.52*feed+0.26*strain+0.22*wear+0.48*ridge+0.093*tear;
        vec2 plate=q*1.09+vec2(strain-0.5,grit-0.5)*vec2(0.18,0.12);
        plate+=vec2(0.09*(flake-0.5),0.045*tear);
        float gap=hnPlateGap(plate);
        float width=0.051+0.247*smoothstep(0.29,0.78,stress);
        float blur=min(0.32,1.21*footprint);
        float split=(1.0-smoothstep(0.018,width+blur,gap))*width/(width+blur);
        float core=split*(0.07+0.90*smoothstep(0.24,0.66,stress));
        float opening=smoothstep(0.457,0.64,stress)*(0.53+0.43*wear);
        // Pressure folds gather just ahead of an exposed channel. Follow
        // its curved boundary, breaking runs with finer oxide mottling.
        float fold=sin(62.0*(feed+0.085*strain+0.041*grit)+3.7*roll.y+1.3*tear);
        float wrinkles=fine*fold*smoothstep(0.18,0.51,wear);
        opening*=1.0+0.067*wrinkles+0.14*tear;
        wear+=0.15*wrinkles;
        exposed=opening+(1.0-opening)*core;
        float branch=abs(flake+0.23*(chip-0.5)-0.52);
        float hair=(1.0-smoothstep(0.009,0.068+footprint,branch))*micro;
        exposed+=hair*(1.0-exposed)*smoothstep(0.21,0.58,stress)*(0.26+0.31*grit);
        exposed=max(exposed,ridge);
        #if HN_LAVA_DETAIL >= 2
            float fault=abs(hnNoise(q*4.3+shear+drift*0.37)+0.15*(chip-0.5)-0.52);
            float line=1.0-smoothstep(0.012,0.076+footprint,fault);
            float edge=1.0-smoothstep(0.053,0.26,gap);
            exposed+=(1.0-exposed)*line*edge*fine*(0.41+0.47*grit);
        #endif
    }
    // A cooler scab shields part of the melt between fine glowing veins.
    // Carry the granular surface in the moving frame of the coarse flow.
    vec2 shell=fall ? vec2(q.x*21.2,q.y*9.4) : rock*22.7;
    float grain=hnNoise(shell+vec2(2.1*strain,3.7*grit));
    float scale=1.0-smoothstep(0.011,0.059,footprint);
    float cinder=smoothstep(0.52,0.80,0.53*grain+0.32*flake+0.15*chip);
    float splitEdge=1.0-smoothstep(0.025,0.18+footprint,abs(grain-0.42));
    exposed*=1.0-scale*cinder*(fall ? 0.61 : 0.76);
    exposed+=scale*(1.0-exposed)*splitEdge*0.17*smoothstep(0.44,0.85,strain);
    exposed=clamp(exposed,0.0,1.0);
    float crust=0.013+0.072*wear*wear;
    return vec3(mix(crust,1.0,exposed),wear,exposed);
}
#endif

// Returns scene-linear emission and leaves only reflected pigment in base.
// Evaluate derivatives before material branches or alpha testing.
vec3 hnLava(inout vec3 base,vec3 relative,vec3 face,float footprint,float time,bool solid) {
    #if HN_LAVA_DETAIL == 0
        float heat=smoothstep(0.06,0.68,base.g+0.16*base.r);
        return base*(1.25+3.2*heat)*HN_LAVA_INTENSITY;
    #else
        #if HN_SURFACE_DETAIL > 0 && HN_NATURAL_RELIEF == 1 && HN_DIAGNOSTIC == 0
            // Remove interpolation noise at a fraction of a millimetre before
            // the warped fault thresholds amplify it as the eye moves.
            vec3 p=floor(cameraPosition)+round((fract(cameraPosition)+relative)*8192.0)/8192.0;
            float micro=1.0-smoothstep(0.009,0.043,footprint);
        #else
            vec3 p=hnEffectPos(relative);
            float micro=0.0;
        #endif
        vec3 pigment=max(base,vec3(0.0));
        float peak=max(max(pigment.r,pigment.g),pigment.b);
        vec3 dye=pigment/max(peak,0.001);
        // Keep cold or custom coloured resource packs in their own hue.
        float ember=smoothstep(0.08,0.48,dye.r-dye.b);
        float fine=1.0-smoothstep(0.045,0.19,footprint);
        float near=1.0-smoothstep(0.13,0.68,footprint);
        float heat;
        if(solid) {
            // Static magma. The texture's hot mineral tracks remain visible,
            // interrupted by patches of cooled rock and tiny open pores.
            vec2 uv=abs(face.y)>0.5 ? p.xz : vec2(abs(face.x)>0.5 ? p.z : p.x,p.y);
            vec2 seam=uv*2.43+vec2(0.23,0.62);
            float cinder=hnNoise(uv*1.81);
            float pits=hnNoise(seam*2.8);
            seam+=vec2(0.33*cinder,0.18*pits);
            #if HN_SURFACE_DETAIL > 0 && HN_NATURAL_RELIEF == 1 && HN_DIAGNOSTIC == 0
                float splinter=hnNoise(uv*17.5+vec2(cinder,pits));
                seam+=micro*vec2(0.095,-0.056)*(splinter-0.5);
                pits=mix(pits,splinter,0.31*micro);
            #endif
            float fissure=hnFracture(seam,footprint*2.43);
            float hotTexel=smoothstep(0.10,0.62,peak);
            float shell=hotTexel*(0.12+0.49*cinder);
            float rupture=fissure*(0.25+0.75*cinder)+0.48*fine*smoothstep(0.79,0.96,pits);
            #if HN_SURFACE_DETAIL > 0 && HN_NATURAL_RELIEF == 1 && HN_DIAGNOSTIC == 0
                // Let the mineral pattern modulate the incandescent seam
                // without tracing every bright atlas texel across the block.
                float natural=near*smoothstep(0.015,0.17,pigment.r-pigment.b);
                shell=mix(shell,0.035+0.27*cinder*pits+0.19*hotTexel,natural);
                rupture+=fissure*natural*(0.35+0.38*splinter*micro);
                peak=mix(peak,0.64+0.29*cinder,natural);
                base=mix(base,vec3(0.18,0.15,0.14)*(0.64+pits),0.77*natural);
            #endif
            heat=mix(0.21,shell+(1.0-shell)*min(rupture,1.0),near);
            base*=0.13+0.08*pits;
        } else {
            bool fall=abs(face.y)<0.54;
            vec2 velocity=clamp(face.y*face.xz*3.6,vec2(-1.0),vec2(1.0))*0.79;
            // On a slope, bound displacement so a small change in normal
            // cannot tear the flow further apart as the game clock ages.
            // The final two seconds ease to the next advected field.
            bool slope=!fall && dot(velocity,velocity)>0.0001;
            float span=slope ? 6.0 : 3600.0;
            float t=mod(time,span);
            // x+z alone mirrors two touching faces and duplicates whole
            // streams diagonally. Vary both coordinates continuously in
            // the perpendicular direction so the skin wraps the corner.
            float across=p.x-p.z;
            vec2 origin=fall ? vec2(p.x+p.z,p.y*0.54+across*0.39) : p.xz;
            if(fall) origin.x+=0.46*(hnNoise(p.xz*1.21)-0.5);
            vec2 speed=fall ? vec2(0.0,-1.36*0.54) : velocity;
            vec3 state=vec3(0.0);
            int samples=t>span-2.0 ? 2 : 1;
            for(int i=0;i<samples;i++) {
                float phase=t-float(i)*span;
                vec3 field=hnLiquidHeat(origin-speed*phase,fall,phase,footprint,fine,micro);
                state=mix(state,field,smoothstep(-2.0,0.0,phase));
            }
            heat=mix(fall ? 0.65 : 0.45,state.x,near);
            vec3 crust=vec3(0.022,0.022,0.026)*(0.12+state.y*state.y);
            base=mix(pigment*0.013,crust,ember*(1.0-state.z));
        }
        // Charcoal, red oxide, liquid orange, then pale gold only at the
        // hottest ruptures. Keep the default peaks inside the GI encoding.
        float energyFraction=heat*heat;
        float amber=energyFraction*energyFraction;
        float white=solid ? 0.0 : smoothstep(0.71,1.0,amber);
        vec3 thermal=vec3(1.0,0.012+0.062*energyFraction+0.113*amber+0.23*white,
                          0.0015+0.009*amber+0.118*white);
        vec3 hue=mix(dye,mix(thermal,dye,0.043),ember);
        float energy=solid ? (0.24+0.76*peak)*3.0 : (0.82+0.18*peak)*6.65;
        return hue*(energy*energyFraction*HN_LAVA_INTENSITY);
    #endif
}
