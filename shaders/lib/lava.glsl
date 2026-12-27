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
            // Fold the cooling skin along the flow. The wall coordinates
            // move down together while the elongated strands shear slowly.
            bool fall=abs(face.y)<0.54;
            vec2 gravity=face.y*face.xz;
            vec2 uv=fall ? vec2(p.x+p.z,0.32*(p.y+1.36*time))
                         : p.xz-clamp(gravity*3.6,vec2(-1.0),vec2(1.0))*time*0.79;
            vec2 drift=time*(fall ? vec2(0.009,-0.006) : vec2(0.047,-0.026));
            vec2 curl=vec2(hnNoise(uv*0.43+drift),hnNoise(uv*0.43-drift+12.4))-0.5;
            vec2 q=uv+curl*(fall ? 0.59 : 1.22);
            vec2 fold=vec2(hnNoise(q*1.28+drift),hnNoise(q*1.34-drift+5.7))-0.5;
            q+=fold*(fall ? 0.22 : 0.46);
            float feed=hnNoise(q*0.78-drift);
            float strain=hnNoise(q*2.37+drift);
            float grit=mix(0.5,hnNoise(q*6.71-drift),fine);
            float stress=0.58*feed+0.29*strain+0.13*grit;

            // The plate edges widen where fresh melt has pushed through.
            // Between them, low relief and oxide mottling survive in the
            // cool, far less reflective surface of each raft.
            vec2 plates=q*1.13+vec2(strain-0.5,grit-0.5)*vec2(0.18,0.087);
            #if HN_SURFACE_DETAIL > 0 && HN_NATURAL_RELIEF == 1 && HN_DIAGNOSTIC == 0
                // Small faults travel with the skin. The carrier flow bends
                // them at longer scales than the chips along each margin.
                vec2 faultUV=vec2(0.83*q.x+0.56*q.y,0.83*q.y-0.56*q.x);
                float faults=hnNoise(faultUV*8.63+vec2(grit,strain));
                float chips=hnNoise(faultUV*18.2+vec2(strain,faults));
                plates+=micro*vec2(0.065*(faults-0.5),0.034*(chips-0.5));
                stress+=micro*(0.087*(faults-0.5)+0.043*(chips-0.5));
            #endif
            float gap=hnPlateGap(plates);
            float width=0.086+0.31*smoothstep(0.24,0.76,stress);
            float filterWidth=min(footprint*1.13,0.24);
            float split=(1.0-smoothstep(0.01,width+filterWidth,gap))*width/(width+filterWidth);
            float core=split*(0.18+0.81*smoothstep(0.23,0.68,stress));
            core*=mix(0.40,1.0,smoothstep(0.19,0.51,0.66*strain+0.34*grit));
            float opening=smoothstep(0.48,0.73,stress)*(0.68+0.23*grit+0.075*strain);
            float exposed=opening+(1.0-opening)*core;
            #if HN_LAVA_DETAIL >= 2
                // A much finer, discontinuous set of splits reaches into
                // the plate interiors near the ragged edges of a hot lead.
                float ridge=abs(hnNoise(q*3.69+fold+drift*0.24)-0.5);
                float hairline=1.0-smoothstep(0.012,0.093+footprint,ridge);
                exposed+=(1.0-exposed)*hairline*fine*smoothstep(0.31,0.73,grit)*0.56;
            #endif
            float crust=0.021+0.070*grit*grit+0.052*stress;
            #if HN_SURFACE_DETAIL > 0 && HN_NATURAL_RELIEF == 1 && HN_DIAGNOSTIC == 0
                // Interrupted filaments branch from the main seam. Keep
                // broad cool patches intact away from the exposed margin.
                float branch=abs(faults-0.49+0.17*(chips-0.5));
                float thread=1.0-smoothstep(0.009,0.065+footprint,branch);
                float rim=1.0-smoothstep(width*0.64,width*2.1,gap);
                exposed+=(1.0-exposed)*thread*rim*micro*(0.24+0.37*grit);
                crust+=micro*(0.062*chips*chips+0.030*faults);
                exposed*=1.0-0.21*micro*smoothstep(0.46,0.82,chips);
            #endif
            if(fall) {
                float cord=hnNoise(vec2(q.x*4.71,q.y*0.73)+drift);
                float strand=1.0-smoothstep(0.018,0.25,abs(cord-0.48));
                float clots=smoothstep(0.53,0.87,strain)*smoothstep(0.38,0.82,grit);
                float sheet=0.32+0.27*feed+0.29*strand-0.27*clots;
                exposed=sheet+(1.0-sheet)*exposed;
            }
            heat=mix(fall ? 0.64 : 0.43,crust+(1.0-crust)*exposed,near);
            base=mix(pigment,vec3(0.43,0.41,0.46),ember*(1.0-exposed)*0.76)
                  *(0.008+0.012*grit);
        }
        // Red-hot mineral margins surround sparse, hotter amber openings.
        // Most of the yellow channel is reserved for the hottest cores.
        float energyFraction=heat*heat;
        float amber=energyFraction*energyFraction;
        vec3 thermal=vec3(1.0,0.024+0.051*energyFraction+0.111*amber,0.003+0.017*amber);
        vec3 hue=mix(dye,mix(thermal,dye,0.074),ember);
        float energy=solid ? (0.24+0.76*peak)*3.0 : (0.54+0.46*peak)*5.9;
        return hue*(energy*energyFraction*HN_LAVA_INTENSITY);
    #endif
}
