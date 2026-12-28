// Only full, low resolution faces qualify. Sprite edges are not texture
// edges in the atlas. Wrap seamless surfaces *inside* their own sprite.
bool hnLowResolutionTile(vec2 halfTile) {
    vec2 extent=2.0*halfTile*vec2(textureSize(gtexture,0));
    return all(lessThan(abs(extent-16.0),vec2(0.55)));
}
vec3 hnGroundSample(vec2 uv,vec2 center,vec2 halfTile,vec3 tintColor,vec3 fallback,float pixel,bool repeatFace) {
    vec2 res=vec2(textureSize(gtexture,0));
    ivec2 lo=ivec2(round((center-halfTile)*res));
    ivec2 hi=ivec2(round((center+halfTile)*res))-1;
    if(any(lessThan(lo,ivec2(0))) || any(greaterThanEqual(hi,ivec2(res)))) return fallback;
    vec2 pos=uv*res-0.5;
    if(!repeatFace) pos=clamp(pos,vec2(lo),vec2(hi));
    ivec2 i=ivec2(floor(pos)),a=i,b=min(i+1,hi);
    if(repeatFace) {
        ivec2 span=hi-lo+1;
        a=lo+((i-lo+span)%span);
        b=lo+((a-lo+1)%span);
    }
    vec4 tl=texelFetch(gtexture,a,0),tr=texelFetch(gtexture,ivec2(b.x,a.y),0);
    vec4 bl=texelFetch(gtexture,ivec2(a.x,b.y),0),br=texelFetch(gtexture,b,0);
    if(min(min(tl.a,tr.a),min(bl.a,br.a))<0.99) return fallback;
    vec2 f=fract(pos);
    // Tighten the texel transition only while the projected footprint
    // can separate the two sides. Preserve a half blend at shared edges.
    float resolve=1.0-smoothstep(0.005,0.048,pixel);
    #if HN_STYLE == 0
        float inset=0.395*resolve;
    #else
        float inset=0.265*resolve;
    #endif
    vec2 w=mix(f,smoothstep(vec2(inset),vec2(1.0-inset),f),0.95*resolve);
    // Preserve the boundary between a mineral inclusion and the stone
    // matrix. Tighten only across strong pigment changes, never alpha.
    vec3 dx=max(abs(tl.rgb-tr.rgb),abs(bl.rgb-br.rgb));
    vec3 dy=max(abs(tl.rgb-bl.rgb),abs(tr.rgb-br.rgb));
    vec2 hard=smoothstep(vec2(0.042),vec2(0.21),vec2(dot(dx,dx),dot(dy,dy)));
    w=mix(w,smoothstep(vec2(0.43),vec2(0.57),f),0.82*hard*resolve);
    vec3 c=mix(mix(tl.rgb,tr.rgb,w.x),mix(bl.rgb,br.rgb,w.x),w.y);
    return mix(hnLinear(c*tintColor),fallback,smoothstep(0.026,0.075,pixel));
}

vec3 hnGroundColor(vec2 uv,vec2 center,vec2 halfTile,vec3 tintColor,vec3 fallback,float pixel) {
    return hnGroundSample(uv,center,halfTile,tintColor,fallback,pixel,false);
}

// Offset long fissures around uneven flakes. The two lips have opposite
// slopes, so the illuminated side changes with the sun, even on laid logs.
void hnBarkRelief(int id,vec2 uv,vec3 u,vec3 v,float pixel,inout vec3 base,inout vec3 n) {
    bool swap=abs(dot(hnTrunkAxis(id),u))>0.5;
    vec2 q=swap ? uv.yx : uv;
    float broad=1.0-smoothstep(0.013,0.063,pixel);
    if(broad<=0.0) return;
    float fine=1.0-smoothstep(0.003,0.015,pixel);
    float warp=hnNoise(q*vec2(4.3,1.65))-0.5;
    vec3 plate=hnHeightSlope(q*vec2(12.0,2.4)+warp*vec2(1.14,0.36));
    vec3 flake=hnHeightSlope(q*vec2(29.1,6.3)+vec2(1.9*warp+plate.x,plate.x));
    float seam=plate.x-0.47+(flake.x-0.5)*0.24;
    float fissure=1.0-smoothstep(0.009,0.125+min(0.07,pixel*3.0),abs(seam));
    float lip=exp2(-85.0*pow(abs(abs(seam)-0.15),2.0));
    float split=smoothstep(0.60,0.94,flake.x)*fine;
    float weather=0.82+0.38*plate.x+0.16*lip;
    base*=mix(vec3(1),vec3(weather)*(1.0-0.71*fissure)*(1.0-0.49*split),broad);
    vec2 slope=plate.yz*vec2(0.48,0.095)*clamp(18.0*seam,-1.0,1.0)*(0.48+fissure);
    slope+=flake.yz*vec2(0.26,0.057)*fine*(0.8+split);
    // Torn fibres catch light along one edge and darken the trough
    // beside it. Vary their length and interrupt them at transverse checks.
    float closeUp=1.0-smoothstep(0.0028,0.009,pixel);
    if(closeUp>0.0) {
        vec2 strip=q*vec2(76.0,13.0)+vec2(5.0*warp+1.8*flake.x,plate.x);
        vec3 fibre=hnHeightSlope(strip);
        vec3 scale=hnHeightSlope(q*vec2(18.0,35.0)+vec2(plate.x,2.1*flake.x));
        float tear=1.0-smoothstep(0.02,0.21,abs(fibre.x-0.34));
        float scute=smoothstep(0.29,0.75,scale.x+0.22*(fibre.x-0.5));
        float chip=tear*scute;
        base*=1.0+closeUp*(0.44*(fibre.x-0.47)+0.26*(scute-0.5)-0.43*chip);
        slope+=closeUp*(vec2(0.34,0.088)*fibre.yz*(0.56+chip)+vec2(0.055,0.10)*scale.yz);
    }
    if(swap) slope=slope.yx;
    n=normalize(n-broad*(u*slope.x+v*slope.y));
}

// Coordinates across, then along the fibres. The same tree can be standing,
// on its side or cut into boards. End grain is radial, with an off-axis pith.
vec3 hnTimber(int id,vec2 uv,vec3 u,vec3 v,vec3 face,float pixel,inout vec3 base) {
    vec3 axis=hnTrunkAxis(id);
    bool endGrain=hnLogEnd(id) && abs(dot(face,axis))>0.5;
    bool swap=id==128 || abs(dot(axis,u))>0.5;
    vec2 q=swap ? uv.yx : uv;
    vec2 across=vec2(1,0);
    float knots=hnNoise(q*vec2(3.7,1.73));
    if(endGrain) {
        vec2 ring=fract(q)-vec2(0.432,0.527);
        float radius=length(ring);
        across=ring/max(radius,0.001);
        q=vec2(radius,dot(q,vec2(1.8,2.1)));
    }
    // Pull fibres around staggered knots without imposing a ring pattern
    // on bark. Cut ends have their own radial growth and short checks.
    vec2 cell=q*vec2(1.5,0.92);
    float seed=hnHash(floor(cell));
    vec2 eye=(fract(cell)-0.5+vec2(0.31,-0.35)*(seed-0.5))*vec2(1.0,1.66);
    float r2=dot(eye,eye);
    float knot=endGrain ? 0.0 : exp2(-r2*46.0)*smoothstep(0.29,0.81,seed);
    float warp=knots*1.23+hnNoise(q*vec2(9.4,3.6))*0.47+eye.x*knot*27.0;
    vec3 fibre=hnHeightSlope(q*vec2(39.0,4.5)+vec2(warp,knots));
    float fade=1.0-smoothstep(0.009,0.033,pixel);
    float checkLine=smoothstep(0.67,0.95,fibre.x+0.25*(knots-0.5));
    float ringLight=sin(108.0*q.x+3.6*warp);
    vec3 thread=hnHeightSlope(q*vec2(97.0,11.0)+vec2(2.3*warp,fibre.x));
    float split=smoothstep(0.63,0.91,thread.x+0.17*(fibre.x-0.5));
    float narrow=1.0-smoothstep(0.004,0.014,pixel);
    float heart=endGrain ? 0.16 : 0.066;
    float weathered=hnNoise(q*vec2(1.55,0.46));
    base*=mix(vec3(0.72,0.67,0.63),vec3(1.02,1.04,1.12),weathered);
    base*=1.0+fade*(0.39*(0.5-fibre.x)+heart*ringLight-0.29*checkLine);
    base*=1.0+narrow*(0.44*(0.5-thread.x)-0.49*split);
    base*=1.0-0.79*knot*exp2(-r2*201.0);
    vec2 slope=across*(fibre.y*(0.16+checkLine*0.27)-0.065*ringLight);
    slope+=narrow*across*thread.y*(0.095+0.20*split);
    slope.y+=0.033*fibre.z;
    if(swap) slope=slope.yx;
    return (u*slope.x+v*slope.y)*fade;
}

#if HN_FOUNDRY == 1
uniform sampler2D hnFoundry;

// Sample the four quadrants as independent repeating images. The raw Iris
// texture need not have a particular wrap or minification filter.
vec4 hnFoundrySample(ivec2 tile,vec2 uv) {
    vec2 p=fract(uv)*512.0-0.5;
    ivec2 i=ivec2(floor(p));
    ivec2 a=tile*512+(i&ivec2(511));
    ivec2 b=tile*512+((i+ivec2(1))&ivec2(511));
    vec2 f=fract(p);
    vec4 lo=mix(texelFetch(hnFoundry,a,0),texelFetch(hnFoundry,ivec2(b.x,a.y),0),f.x);
    vec4 hi=mix(texelFetch(hnFoundry,ivec2(a.x,b.y),0),texelFetch(hnFoundry,b,0),f.x);
    return mix(lo,hi,f.y);
}

void hnFoundryDetail(int id,vec2 uv,vec3 u,vec3 v,vec3 face,float pixel,
                     inout vec3 base,inout vec3 n) {
    vec3 original=base;
    bool wood=hnTimberBlock(id) || id==128;
    bool earth=id==111 || id==112 || id==114 || id==136 || id==154 || id==156 || id==157 || id==164;
    float grass=(id==135 || id==159) ? smoothstep(-0.013,0.024,min(base.g-0.94*base.r,base.g-1.06*base.b)) : 0.0;
    bool turf=grass>0.0;
    ivec2 tile=wood ? ivec2(1,0) : (turf ? ivec2(0,1) :
               (earth || id==135 ? ivec2(1,1) : ivec2(0,0)));
    float body=1.0-smoothstep(0.054,0.24,pixel);
    float mid=1.0-smoothstep(0.018,0.074,pixel);
    float nearField=1.0-smoothstep(0.005,0.016,pixel);
    const mat2 turn=mat2(0.8,0.6,-0.6,0.8);
    vec3 axis=hnTrunkAxis(id);
    bool endGrain=hnLogEnd(id) && abs(dot(face,axis))>0.5;
    bool swap=wood && (id==128 || abs(dot(u,axis))>0.5);
    vec2 q=wood ? (swap ? uv.yx : uv) : turn*uv;
    // The slow modulation is in world space and independent of the atlas
    // period. Use the original tangent frame for cut ends and laid logs.
    float bank=hnNoise(q*(wood ? vec2(1.55,0.46) : vec2(0.83,0.69)))-0.5;
    vec3 flake=hnHeightSlope(q*(wood ? vec2(15.0,2.4) : vec2(8.0,9.7))+bank);
    vec2 relief=(flake.yz*vec2(0.115,wood ? 0.018 : 0.115))*mid;
    vec2 radial=vec2(1.0,0.0);
    if(endGrain) {
        vec2 ring=fract(q)-vec2(0.432,0.527);
        float radius=length(ring);
        radial=ring/max(radius,0.001);
        q=vec2(radius,dot(q,vec2(0.7,0.4)));
        float phase=112.0*radius+4.3*bank+1.2*flake.x+1.8*sin(23.0*radius+bank);
        // Short radial checks start at the rim. Their width grows with
        // the footprint while their contrast falls away.
        float split=abs(dot(ring,vec2(0.83,-0.56))+0.026*(flake.x-0.5));
        float cut=(1.0-smoothstep(0.0,0.005+pixel,split))*smoothstep(0.15,0.39,radius);
        base*=1.0+0.21*mid*sin(phase)-0.52*nearField*cut;
        relief=radial*0.13*mid*cos(phase);
    }
    float strength=1.0;
    if(id==114) strength=0.32;
    if(id==111 || id==128) strength=0.74;
    if(id==129 || id==137 || id==152 || id==155 || id==150) strength=0.54;
    if(id==151 || id==158 || id==162 || id==153) strength=0.25;
    if(hnTimberBlock(id) && !hnBark(id)) strength=0.60;
    if(wood) {
        base*=mix(vec3(0.73,0.65,0.59),vec3(1.01,1.04,1.11),bank+0.5);
    } else if(turf) {
        vec3 olive=mix(vec3(1.13,0.68,0.95),vec3(1.52,0.90,0.74),0.5+bank);
        base=mix(base,mix(base*olive,vec3(hnLuma(base)),0.095),grass);
    }
    base*=1.0+strength*(0.22*bank+0.38*mid*(flake.x-0.5));
    if(nearField>0.0) {
        vec2 scale=wood ? vec2(0.61,0.49) : (turf ? vec2(0.38) : vec2(0.40));
        vec2 warp=bank*(wood ? vec2(0.035,0.06) : vec2(0.082,-0.057));
        vec4 detail=hnFoundrySample(tile,q*scale+warp);
        vec2 slope=(detail.rg-0.5)*2.0;
        // Center each channel on its measured tile mean so the transition
        // preserves the average albedo and the original biome tint.
        bool rock=tile==ivec2(0,0);
        float pigment=detail.b-(rock ? 0.512 : (wood ? 0.466 : 0.459));
        float mask=detail.a-(rock ? 0.352 : (wood ? 0.442 : 0.518));
        vec3 stain=wood ? vec3(0.19,0.04,-0.11) : vec3(0.14,0.02,-0.13);
        if(turf) stain=vec3(0.47,0.09,-0.30)*grass;
        if(endGrain) slope=radial*slope.x;
        else if(wood) pigment-=0.12*(1.0-smoothstep(0.04,0.24,detail.b));
        #if HN_SURFACE_DETAIL == 2
            float fine=1.0-smoothstep(0.003,0.009,pixel);
            if(fine>0.0) {
                vec4 grit=hnFoundrySample(ivec2(1,1),turn*q*0.92+warp);
                slope+=transpose(turn)*(grit.rg-0.5)*(fine*0.67);
                pigment+=(grit.b-0.46)*0.43*fine;
            }
        #endif
        relief+=nearField*slope*(wood ? 0.94 : (turf ? 0.53 : 0.94));
        base*=max(vec3(0.21),1.0+nearField*strength*(pigment*1.43+stain*mask));
    }
    if(!wood) relief=transpose(turn)*relief;
    if(swap) relief=relief.yx;
    vec3 slope=strength*(u*relief.x+v*relief.y);
    base=mix(original,clamp(base,0.0,1.0),body);
    n=normalize(n-body*(slope-face*dot(slope,face)));
}
#endif

// Resolve a few individual laid blades between the larger standing tufts.
// The cell is one texel wide at the stock scale. Its rib and folded sides
// share the same width and disappear together below the sample footprint.
void hnTurfBlade(vec2 p,vec3 u,vec3 v,float pixel,inout vec3 base,inout vec3 n) {
    float visible=1.0-smoothstep(0.004,0.021,pixel);
    if(visible<=0.0) return;
    const mat2 turn=mat2(0.8,0.6,-0.6,0.8);
    for(int j=0;j<2;j++) {
        mat2 rot=j==0 ? turn : transpose(turn);
        vec2 q=(rot*p)*vec2(16.0,9.0);
        q+=0.29*sin(q.yx*0.91);
        q.y+=floor(q.x)*0.38;
        float seed=hnHash(floor(q));
        vec2 local=fract(q);
        float t=local.y;
        float x=local.x-0.5+(seed-0.5)*1.8*t*(1.0-t);
        float width=(0.15+0.13*seed)*4.0*t*(1.0-t);
        float aa=max(pixel*11.0,0.024);
        float blade=visible*smoothstep(-aa,aa,width-abs(x));
        float fold=clamp(x/max(0.04,width),-1.0,1.0);
        float ridge=1.0-smoothstep(0.01,0.19+aa,abs(fold));
        base*=1.0+blade*(0.36*(seed-0.5)+0.31*(t-0.5)-0.13*fold+0.093*ridge);
        vec2 slope=transpose(rot)*vec2(0.32*fold,0.18*t-0.06);
        n=normalize(n+blade*(u*slope.x+v*slope.y));
    }
}

void hnSurfaceDetail(int id,vec3 relative,vec3 face,float pixel,inout vec3 base,inout vec3 n) {
    if(pixel>=0.24) return;
    vec3 u=abs(face.x)>0.5 ? vec3(0,0,1) : vec3(1,0,0);
    vec3 v=abs(face.y)>0.5 ? vec3(0,0,1) : vec3(0,1,0);
    // Fold only the integer part. Sub-block offsets survive even when a
    // long journey has exhausted the mantissa of absolute world positions.
    vec3 local=relative+fract(cameraPosition);
    vec3 cell=mod(mod(floor(cameraPosition),1024.0)+floor(local)+256.0,1024.0);
    vec3 t=cell+fract(local)-512.0;
    vec3 p=256.0-abs(t);
    vec2 uv=vec2(dot(p,u),dot(p,v));
    u*=dot(t,u)<=0.0 ? 1.0 : -1.0;
    v*=dot(t,v)<=0.0 ? 1.0 : -1.0;
    if(id==135 && face.y>0.99) hnTurfBlade(uv,u,v,pixel,base,n);
    if(hnBark(id) && hnContinuousFace(id,face))
        hnBarkRelief(id,uv,u,v,pixel,base,n);
    #if HN_FOUNDRY == 1
        if(all(equal(textureSize(hnFoundry,0),ivec2(1024)))) {
            hnFoundryDetail(id,uv,u,v,face,pixel,base,n);
            return;
        }
    #endif
    float body=1.0-smoothstep(0.054,0.24,pixel);
    float fine=1.0-smoothstep(0.008,0.032,pixel);
    float grit=1.0-smoothstep(0.004,0.016,pixel);
    vec3 original=base;
    vec3 slope=vec3(0.0);
    // Rotate individual scales away from each other and the sprite lattice.
    const mat2 rot=mat2(0.8,0.6,-0.6,0.8);
    if(hnTimberBlock(id) || id==128) {
        slope=hnTimber(id,uv,u,v,face,pixel,base);
    } else {
        float bank=hnNoise(uv*1.6+vec2(0.71,-0.42));
        float mid=1.0-smoothstep(0.022,0.079,pixel);
        vec3 chip=mix(vec3(0.5,0,0),hnHeightSlope(rot*uv*13.0+bank),mid);
        vec3 grain=mix(vec3(0.5,0,0),hnHeightSlope(uv*42.0+chip.x*1.4),fine);
        vec2 ridge=transpose(rot)*chip.yz;
        vec2 relief=vec2(0.0);
        float speckle=grain.x-0.5;
        if(id==135 || id==159) {
            float green=smoothstep(-0.013,0.024,min(base.g-0.94*base.r,base.g-1.06*base.b));
            // Cross two stands of short blades and let the soil show through
            // the thinner patches. Retain the biome's existing grass tint.
            vec3 blade=hnHeightSlope(rot*uv*vec2(53.0,14.0)+vec2(1.9*chip.x,bank));
            vec3 thatch=hnHeightSlope(vec2(uv.x-0.39*uv.y,uv.y)*vec2(74.0,18.0)+grain.x);
            float hay=smoothstep(0.34,0.87,bank+0.36*(chip.x-0.5));
            vec3 olive=mix(vec3(1.13,0.68,0.95),vec3(1.52,0.90,0.74),hay);
            vec3 root=base*(1.0+0.45*(chip.x-0.5)+0.78*speckle);
            base=mix(base*olive,vec3(hnLuma(base)),0.095);
            base*=1.0+0.52*(chip.x-0.5)+fine*0.87*(blade.x-0.5)+grit*0.65*(thatch.x-0.5);
            base=mix(root,base,green);
            relief=ridge*0.18+fine*(transpose(rot)*(blade.yz*vec2(0.35,0.13)))
                   +grit*vec2(thatch.y,thatch.z*0.3-0.39*thatch.y)*0.24;
            relief=mix(ridge*0.16+grain.yz*0.21,relief,green);
        } else if(id==111 || id==112 || id==114 || id==136 || id==154 || id==156 || id==157 || id==164) {
            float strength=id==114 ? 0.30 : (id==111 ? 0.69 : 1.0);
            float pits=smoothstep(0.62,0.94,grain.x);
            base*=1.0+strength*((bank-0.52)*0.26+(chip.x-0.5)*0.37+fine*(speckle*0.78-0.40*pits));
            vec3 sand=hnHeightSlope(rot*uv*89.0+0.65*chip.x);
            float sandFade=1.0-smoothstep(0.004,0.013,pixel);
            float gritMask=smoothstep(0.69,0.92,sand.x);
            base*=1.0+strength*sandFade*((sand.x-0.5)*0.55-0.53*gritMask);
            relief=strength*(0.11*ridge+grain.yz*0.245+transpose(rot)*sand.yz*0.21*sandFade);
        } else {
            // Follow an irregular fault through the rock. A narrow occluded
            // seam sits between the two oppositely tilted sides of the lip.
            vec3 bed=hnHeightSlope(vec2(uv.x+uv.y*0.41,uv.y-uv.x*0.28)*vec2(2.25,4.9)
                                    +bank+chip.x*0.31+speckle*0.088);
            float offset=bed.x-0.49;
            float width=0.030+min(0.085,2.1*pixel);
            float fault=(1.0-smoothstep(0.0,width,abs(offset)))*fine
                        *smoothstep(0.23,0.69,bank+0.25*speckle);
            float mineral=smoothstep(0.68,0.94,grain.x+0.25*(chip.x-0.5))*fine;
            float strength=id==137 || id==129 ? 0.46 : 0.81;
            vec2 walls=vec2(bed.y-0.45*bed.z,bed.z+0.25*bed.y);
            relief=strength*(ridge*0.15+grain.yz*0.22+walls*0.56*fault*clamp(offset*80.0,-1.0,1.0));
            base*=1.0+strength*(0.35*(bed.x-0.5)+0.43*(chip.x-0.5)+fine*0.56*speckle
                                  -0.54*fault+mineral*0.43);
        }
        slope=u*relief.x+v*relief.y;
    }
    #if HN_SURFACE_DETAIL == 2
        if(grit>0.0) {
            vec3 crystal=hnHeightSlope(transpose(rot)*uv*119.0);
            vec2 micro=transpose(rot)*crystal.yz;
            float sub=grit*(1.0-smoothstep(0.003,0.009,pixel));
            slope+=(u*micro.x+v*micro.y)*(0.135*sub);
            base*=1.0+sub*(crystal.x-0.5)*0.52;
        }
    #endif
    base=mix(original,clamp(base,0.0,1.0),body);
    n=normalize(n-body*(slope-face*dot(slope,face)));
}
