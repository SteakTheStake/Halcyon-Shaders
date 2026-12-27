#ifndef HN_FLORA_GLSL
#define HN_FLORA_GLSL
#include "/lib/wind.glsl"

// Both draws use the undeformed vertex and the block-local coordinate
// 0.5 - at_midBlock.xyz / 64. A corner of the crown belongs to every
// adjacent face. A stem instead has one root shared by both crossed cards.
vec3 hnPlantOffset(int kind,vec3 relative,vec3 local,vec3 camera,float time,float rain) {
    #if HN_VEGETATION > 0
        if(!hnFoliage(kind) || kind==121) return vec3(0.0);
        bool vine=kind==132;
        bool crown=hnCanopy(kind) || vine;
        bool tall=kind==130 || kind==131;
        float upper=kind==131 ? 1.0 : 0.0;
        float h=clamp((local.y+upper)*(tall ? 0.5 : 1.0),0.0,1.0);
        if(!crown && h<=0.0) return vec3(0.0);
        vec3 cell=relative+fract(camera);
        vec3 root=floor(cell-(crown ? vec3(0.0) : local)+0.5);
        root.y-=upper;
        vec3 delta=root-fract(camera);
        float range=1.0-smoothstep(42.0,84.0,length(delta));
        if(range<=0.0) return vec3(0.0);

        // Integer spatial harmonics meet at both ends of the 1024 m tile.
        // Integrating the rotating wind gives a closed orbit with downwind
        // velocity. Rotating the world coordinates would whip distant trees.
        vec3 p=mod(mod(floor(camera),1024.0)+root,1024.0)*(6.28318530718/1024.0);
        vec2 wind=hnWind(time);
        vec2 side=vec2(-wind.y,wind.x);
        vec2 front=p.xz+side*10.8;
        float a=dot(front,vec2(26.0,-35.0))+13.0*p.y;
        float b=dot(front,vec2(51.0,19.0))-22.0*p.y;
        float gust=0.5+0.30*sin(a+0.85*sin(b))+0.20*sin(b);
        float clockPhase=time*0.001745329252;
        float flex=dot(p,vec3(63.0,47.0,-81.0))-clockPhase*955.0;
        float sway=sin(flex+1.8*gust);
        float ripple=dot(p,vec3(-193.0,83.0,129.0))+clockPhase*2181.0;
        float flutter=sin(ripple+0.8*sway);
        #if HN_VEGETATION >= 2
            // Smaller eddies shake the tips after the larger branch bends.
            flutter+=0.46*sin(dot(p,vec3(319.0,191.0,274.0))-clockPhase*3675.0+1.34*flutter);
        #endif
        float pressure=(0.29+0.71*gust)*(1.0+0.55*rain)*range;
        if(crown) {
            float bend=vine ? 0.009 : (kind==118 ? 0.030 : (kind==119 ? 0.060 : 0.049));
            float twist=kind==118 ? 0.09 : 0.18;
            vec2 shift=wind*(0.48+0.52*sway+twist*flutter)
                      +side*(0.25*cos(flex)+twist*flutter);
            return vec3(shift.x,0.14*flutter-0.09*sway,shift.y)*(pressure*bend);
        }
        // Higher leaves trail the stem. Weight toward the free end and
        // shorten the vertical projection as the stem leans.
        float lengthScale=tall ? 2.0 : 1.0;
        float reach=tall ? 0.206 : (kind==120 ? 0.083 : 0.131);
        float bend=sin(flex+1.8*gust-0.85*h);
        vec2 drift=wind*(0.64+0.44*bend+0.14*flutter*h)
                  +side*(0.27*cos(flex-0.85*h)+0.18*flutter*h);
        drift*=pressure*reach*h*(0.56+0.44*h);
        float dip=-0.5*dot(drift,drift)/max(0.01,lengthScale*h);
        return vec3(drift.x,dip,drift.y);
    #else
        return vec3(0.0);
    #endif
}

// Integer plant and leaf coordinates keep the markings on the moving card.
// Independent of the camera, elapsed time, texture atlas and wind phase.
float hnPlantSeed(vec3 cell) {
    vec3 q=fract(cell*vec3(0.31721,0.13787,0.23983));
    q+=dot(q,q.zxy+13.41);
    return fract((q.x+q.z)*q.y);
}

// Work in linear light and retain the atlas silhouette. Separate green
// tissue from fruit, petals and pale foliage before altering its pigments.
void hnPlantSurface(int kind,vec3 world,vec3 local,vec3 face,float footprint,float sky,
                    inout vec3 base,inout vec3 n,inout float ao,inout float transmission) {
    #if HN_VEGETATION > 0
        if(!hnFoliage(kind) || kind==121) return;
        bool canopy=hnCanopy(kind) || kind==132;
        bool needle=kind==118;
        bool tall=kind==130 || kind==131;
        float upper=kind==131 ? 1.0 : 0.0;
        float h=clamp((local.y+upper)*(tall ? 0.5 : 1.0),0.0,1.0);
        float detail=1.0-smoothstep(0.008,0.043,footprint);
        float fine=1.0-smoothstep(0.002,0.012,footprint);
        vec3 tangent=abs(face.y)>0.9 ? vec3(1,0,0) : normalize(vec3(face.z,0.0,-face.x));
        vec3 origin=floor(world-local+0.5);
        vec3 rest=origin+local;
        origin.y-=upper;
        float seed=hnPlantSeed(origin);
        float excess=max(0.0,base.g-max(base.r,base.b));
        float green=smoothstep(0.04,0.33,excess/max(base.g,0.005));
        float sunny=smoothstep(0.44,1.0,sky);
        float exposure=sunny;
        float dry=0.0;

        if(canopy) {
            // Vary the balance of cool shade and warm new growth over
            // several blocks. Local relief comes from folded tissue below.
            float dapple=sin(dot(rest,vec3(0.84,1.21,-0.69))
                            +0.77*sin(dot(rest,vec3(-1.34,0.63,0.88))));
            exposure=clamp(sunny*(0.66+0.28*face.y+0.14*dapple),0.0,1.0);
            base*=1.0+0.046*dapple;
            ao*=mix(0.93,1.0,exposure);
            float vein=0.0;
            if(detail>0.0) {
                vec2 uv=vec2(dot(local,tangent),dot(local,cross(face,tangent)));
                vec2 tile=uv*(needle ? vec2(13.0,3.8) : vec2(5.6,4.5));
                tile+=vec2(0.67*tile.y,0.0)*(seed-0.5)+seed*vec2(7.37,5.14);
                tile.x+=0.39*floor(tile.y);
                float leaf=hnPlantSeed(vec3(floor(tile),seed));
                float v=fract(tile.y);
                float span=4.0*v*(1.0-v);
                float u=fract(tile.x)-0.5+0.26*(leaf-0.5)*span;
                // Stop the ridge before the leaf edge. The same fold
                // governs normal, pigment and backlit thickness.
                float body=span*(1.0-smoothstep(0.21,0.49,abs(u)));
                float ridge=1.0-smoothstep(0.016,0.12,abs(u));
                float ribs=abs(fract(v*(2.7+1.8*leaf)-1.52*abs(u)+0.5)-0.5);
                float branches=needle ? 0.0 : fine*(1.0-smoothstep(0.025,0.19,ribs));
                float tissue=body*(needle ? fine : detail);
                vein=max(ridge,0.68*branches)*tissue;
                float fold=clamp(u*9.0,-1.0,1.0)*tissue;
                vec3 axis=cross(face,tangent);
                n=normalize(n+tangent*(0.158*fold+0.085*(leaf-0.5)*tissue)
                              +axis*(0.12*(v-0.5)*tissue+0.038*vein));
                base*=1.0+tissue*(0.24*(leaf-0.5)-0.067*fold)+0.11*vein;
                dry=smoothstep(0.76,0.99,leaf)*tissue*(0.5+0.5*v);
            }
            transmission+=(needle ? 0.09 : (kind==119 ? 0.17 : 0.21))*(1.0-0.82*vein);
        } else {
            float tip=smoothstep(0.04,0.93,h);
            float rib=0.0;
            if(detail>0.0) {
                // Continuous stem coordinates through both halves of a
                // tall plant. Vary the pitch and lean between clumps.
                float x=dot(local-0.5,tangent);
                float row=x*(12.3+3.7*seed)+6.18*seed;
                row+=h*(1.42*seed-0.71+0.43*sin(x*9.0+3.9*seed));
                float blade=hnPlantSeed(vec3(floor(row),seed,0.0));
                float u=fract(row)-0.5;
                float width=1.0-smoothstep(0.31,0.5,abs(u));
                float fold=clamp(5.0*u,-1.0,1.0)*width;
                rib=(1.0-smoothstep(0.025,0.18,abs(u)))*fine;
                // Hairline striations also give pale petals a fine texture
                // without shifting their hue toward the color of the stem.
                float fiber=sin(19.0*u+blade*6.28+h*3.1)*fine*width;
                float tissue=mix(0.47,1.0,green);
                base*=1.0+tissue*(detail*width*(0.22*(blade-0.5)-0.078*fold)
                               +0.094*rib+0.043*fiber);
                n=normalize(n+tangent*(detail*tissue*(0.19*fold+0.046*fiber)));
                dry=smoothstep(0.64,0.96,blade)*width*detail*(0.24+0.76*h*h);
            }
            ao*=mix(0.79,1.0,smoothstep(0.0,0.64,h));
            base*=mix(0.89,1.0,tip);
            n=normalize(n+vec3(0.0,0.16+0.21*tip,0.0));
            transmission+=mix(0.052,kind==120 ? 0.22 : 0.165,tip)*(1.0-0.5*rib*green);
        }

        // Redistribute a fraction of excess green into the red and blue
        // channels. Keep shadowed foliage cooler and needle tips less gold.
        vec3 shade=vec3(0.132,-0.091,0.197);
        vec3 sunlit=needle ? vec3(0.176,-0.082,0.117) : vec3(0.292,-0.108,0.073);
        base+=excess*green*mix(shade,sunlit,exposure);
        base*=1.0+green*dry*vec3(0.36,-0.16,-0.17);
    #endif
}
#endif
