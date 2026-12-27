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

// Geometry carries the silhouette and the atlas supplies species color.
// The existing direct-light path applies transmission under solar visibility.
// Inputs here are linear, with footprint in world metres per fragment.
void hnPlantSurface(int kind,vec3 world,vec3 local,vec3 face,float footprint,float sky,
                    inout vec3 base,inout vec3 n,inout float ao,inout float transmission) {
    #if HN_VEGETATION > 0
        if(!hnFoliage(kind) || kind==121) return;
        bool canopy=hnCanopy(kind) || kind==132;
        bool needle=kind==118;
        bool tall=kind==130 || kind==131;
        float h=clamp((local.y+(kind==131 ? 1.0 : 0.0))*(tall ? 0.5 : 1.0),0.0,1.0);
        float detail=1.0-smoothstep(0.009,0.047,footprint);
        vec3 tangent=abs(face.y)>0.9 ? vec3(1,0,0) : normalize(vec3(face.z,0.0,-face.x));
        vec3 axis=cross(face,tangent);
        vec2 uv=vec2(dot(local,tangent),dot(local,axis));
        float sunny=smoothstep(0.44,1.0,sky);
        if(canopy) {
            // Cool the shaded interior and warm exposed growth. Limit the
            // shift on blossom and pale leaves by testing the incoming tint.
            float green=smoothstep(0.0,0.085,base.g-0.5*(base.r+base.b));
            float dapple=sin(dot(world,vec3(0.84,1.21,-0.69))
                             +0.77*sin(dot(world,vec3(-1.34,0.63,0.88))));
            float top=clamp(sunny*(0.64+0.28*face.y+0.12*dapple),0.0,1.0);
            vec3 tip=needle ? vec3(1.06,1.04,0.99) : vec3(1.20,1.07,0.88);
            base*=mix(vec3(1.0),mix(vec3(0.85,0.94,1.13),tip,top),green);
            base*=1.0+0.054*dapple;
            ao*=mix(0.91,1.0,top);
            float vein=0.0;
            if(detail>0.0) {
                // A gently bent midrib, paired secondary veins and a fold
                // about the midrib. The fold has zero slope at cell borders.
                vec2 tile=uv*(needle ? vec2(10.0,3.0) : vec2(4.0,3.0));
                float v=fract(tile.y);
                float u=fract(tile.x+0.16*sin(6.2831853*v)+0.23*floor(tile.y))-0.5;
                float ribs=abs(fract(3.0*v-1.65*abs(u)+0.5)-0.5);
                float fine=1.0-smoothstep(0.003,0.019,footprint);
                float limb=1.0-smoothstep(0.018,0.11,abs(u));
                float fork=1.0-smoothstep(0.036,0.17,ribs);
                float taper=4.0*v*(1.0-v);
                vein=max(limb,fork*0.68*fine)*taper*detail;
                float fold=sin(6.2831853*u)*taper*(needle ? fine : detail);
                n=normalize(n+0.105*fold*tangent+axis*(0.048*fold*(1.0-2.0*v)));
                base*=1.0+0.095*vein;
            }
            // Thicker ribs scatter less light through the underside.
            transmission+=(needle ? 0.095 : (kind==119 ? 0.19 : 0.245))*(1.0-0.75*vein);
        } else {
            // Preserve petal hue and keep the base shaded where stems cross.
            float tip=smoothstep(0.04,0.93,h);
            float blade=detail*sin(uv.x*46.0+2.0*h+0.64*sin(uv.x*13.0));
            ao*=mix(0.80,1.0,smoothstep(0.0,0.64,h));
            base*=mix(0.88,1.055,tip)+0.035*blade;
            n=normalize(n+vec3(0.0,0.18+0.24*tip,0.0)+0.085*blade*tangent);
            transmission+=mix(0.06,kind==120 ? 0.27 : 0.19,tip);
        }
    #endif
}
#endif
