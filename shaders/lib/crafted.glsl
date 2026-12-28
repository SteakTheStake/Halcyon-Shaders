// Average four interior, opaque texels in this sprite only. The oak, cherry,
// dark oak and Nether palettes come from the atlas without stamping its
// painted ends across the new boards. A cutout or cropped sprite is ineligible.
vec3 hnBoardStock(sampler2D atlasMap,vec2 midpoint,vec3 color,vec3 fallback) {
    ivec2 size=textureSize(atlasMap,0);
    ivec2 lo=ivec2(round(midpoint*vec2(size)))-8;
    if(any(lessThan(lo,ivec2(0))) || any(greaterThan(lo+16,size))) return fallback;
    vec4 a=texelFetch(atlasMap,lo+ivec2(3,1),0);
    vec4 b=texelFetch(atlasMap,lo+ivec2(12,5),0);
    vec4 c=texelFetch(atlasMap,lo+ivec2(5,9),0);
    vec4 d=texelFetch(atlasMap,lo+ivec2(10,13),0);
    if(min(min(a.a,b.a),min(c.a,d.a))<0.99) return fallback;
    return hnLinear((a.rgb+b.rgb+c.rgb+d.rgb)*(0.25*color));
}

vec2 hnCoursePigment(vec2 uv) {
    #if HN_STYLE == 0
        return (floor(uv*16.0)+0.5)/16.0;
    #else
        return uv;
    #endif
}

void hnSetStone(int id,vec2 uv,float pixel,inout vec3 base,out vec2 slope,
                inout float ao,out vec4 optical,out vec4 properties) {
    bool slate=id==189;
    vec3 rock=slate ? vec3(0.068,0.068,0.087) : vec3(0.229,0.229,0.221);
    float visible=1.0-smoothstep(0.036,0.145,pixel);
    float medium=1.0-smoothstep(0.010,0.044,pixel);
    float fine=1.0-smoothstep(0.003,0.012,pixel);
    vec2 paint=hnCoursePigment(uv);
    float edge=0.09, seed=0.5, wear=0.5;
    vec3 grain=vec3(0.5,0,0), grit=grain;
    slope=vec2(0);
    if(visible>0.0) {
        vec4 stone=hnCobbleCourse(uv,slope);
        edge=stone.x;
        seed=stone.y;
        wear=stone.z;
        // Limit steep shoulders at grazing incidence. The actual vertex
        // position retains the full height, including the base of the joint.
        slope*=(1.0-smoothstep(0.009,0.058,pixel))*inversesqrt(1.0+0.49*dot(slope,slope));
        if(medium>0.0) {
            grain=hnHeightSlope(uv*vec2(28.2,33.7)+vec2(1.8*wear,seed));
            slope+=grain.yz*medium*0.22;
        }
        if(fine>0.0) {
            grit=hnHeightSlope(uv*103.0+vec2(2.3*grain.x,wear));
            slope+=grit.yz*fine*0.20;
            #if HN_SURFACE_DETAIL == 2
                if(pixel<0.004) slope+=hnHeightSlope(uv*206.0+grit.x).yz*0.09*(1.0-smoothstep(0.001,0.004,pixel));
            #endif
        }
    }
    float blur=min(0.033,pixel*0.53);
    float stone=mix(0.80,smoothstep(0.002-blur,0.021+blur,edge),visible);
    float recess=mix(0.27,1.0-smoothstep(0.001,0.041,edge),visible);
    float mineral=visible*(hnNoise(paint*vec2(11,16)+seed)-0.5);
    float fleck=medium*(grain.x-0.5)+fine*(grit.x-0.5)*0.63;
    float pit=smoothstep(0.25,0.56,fleck);
    slope+=0.17*pit*grit.yz*fine;
    vec3 tone=vec3(0.58,0.47,0.36)*visible*(seed-0.5);
    rock*=1.0+tone+0.52*mineral;
    #if HN_STYLE != 0
        rock*=1.0+0.24*medium*(wear-0.5)+0.38*fleck;
    #endif
    float moss=0.0;
    vec3 pigment=mix(slate ? vec3(0.031,0.030,0.042) : vec3(0.100,0.095,0.085),rock,stone);
    if(id==188) {
        // Broad, irregular patches bridge the gaps and feather into the
        // rock. The two kinds share the same mesh at every contact.
        float damp=hnNoise(paint*2.81+vec2(6.32,15.1));
        float sprouts=hnNoise(paint*15.7+vec2(damp,-damp));
        float cover=0.58*damp+0.29*sprouts+0.24*recess+0.14*mineral;
        moss=mix(0.41,smoothstep(0.435,0.600,cover),visible);
        vec3 cushion=mix(vec3(0.022,0.046,0.012),vec3(0.148,0.213,0.047),
                         mix(0.49,sprouts,visible));
        pigment=mix(pigment,cushion,moss);
        slope+=moss*(0.15*medium*grain.yz+0.19*fine*grit.yz);
    }
    base=clamp(pigment,0.0,1.0);
    ao*=1.0-0.47*recess*(1.0-0.55*moss)-0.22*pit;
    float rough=mix(0.91,slate ? 0.55 : 0.67,stone)-0.22*mineral+0.21*fleck;
    float f0=mix(0.038,0.057,stone*(0.5+mineral));
    optical=vec4(vec3(mix(f0,0.027,moss)),clamp(mix(rough,0.95,moss),0.35,0.985));
    properties=vec4(0,mix(mix(0.92,slate ? 0.33 : 0.56,stone),0.96,moss),0.10*moss,0);
}

// A short elliptical knot bends the latewood bands around it. The longer
// light fibres have their own slope and a smoother finish along the grain.
void hnSetBoards(vec2 uv,float pixel,inout vec3 base,out vec2 slope,
                 inout float ao,out vec4 optical,out vec4 properties) {
    vec4 board=hnBoardCourse(uv,slope);
    float joint=board.x, seed=board.y;
    float visible=1.0-smoothstep(0.049,0.19,pixel);
    float medium=1.0-smoothstep(0.008,0.034,pixel);
    float fine=1.0-smoothstep(0.0025,0.010,pixel);
    float blur=min(pixel*0.48,0.033);
    float gap=(1.0-smoothstep(0.002-blur,0.009+blur,joint))*min(1.0,0.013/max(pixel,0.001))*visible;
    slope*=(1.0-smoothstep(0.004,0.032,pixel))*inversesqrt(1.0+0.62*dot(slope,slope));
    vec2 paint=hnCoursePigment(uv);
    float growth=hnNoise(paint*vec2(2.4,13.7)+seed*13.1)-0.5;
    float grain=0.0, knot=0.0, nail=0.0, dent=0.0, dimple=0.0;
    if(medium>0.0) {
        vec2 local=fract(hnBoardCell(uv))-0.5;
        vec2 eye=(local-vec2(0.43,0.32)*(seed-0.5))*vec2(5.2,3.8);
        float r2=dot(eye,eye);
        float bend=exp2(-2.9*r2)*smoothstep(0.46,0.80,seed);
        knot=medium*bend*exp2(-8.6*r2);
        float sweep=hnNoise(uv*vec2(2.4,8.1)+seed*13.1);
        float warp=2.5*sweep+3.5*eye.y*bend;
        vec3 streak=hnHeightSlope(uv*vec2(4.4,42.0)+vec2(seed*19.6,warp));
        float phase=uv.y*127.0+warp*3.2+streak.x*1.7;
        float groove=1.0-smoothstep(0.012,0.18,abs(streak.x-0.29));
        knot+=0.45*medium*groove;
        grain=medium*(0.68*(streak.x-0.5)+0.20*sin(phase));
        slope+=medium*(streak.yz*vec2(0.025,0.22)*(1.0+1.5*groove*clamp(14.0*(streak.x-0.29),-1.0,1.0))
                       +vec2(0,0.095*cos(phase)));
        if(fine>0.0) {
            vec3 thread=hnHeightSlope(uv*vec2(15.0,123.0)+vec2(seed,2.6*warp+streak.x));
            slope+=thread.yz*vec2(0.017,0.17)*fine;
            grain+=0.41*fine*(thread.x-0.5);
        }
        // Offset each head inward from an end. Countersunk shoulders turn
        // back toward the iron disc and the center catches a hammer dent.
        float side=local.x<0.0 ? -1.0 : 1.0;
        float fixing=hnHash(floor(hnBoardCell(uv))+vec2(6.0*side,31.0));
        if(fixing>0.71 && abs(local.x)>0.35) {
            vec2 pin=vec2(local.x-side*0.40625,local.y*0.25-(seed-0.5)*0.125);
            float radius=length(pin);
            nail=medium*(1.0-smoothstep(0.013-blur,0.016+blur,radius));
            dent=medium*(1.0-smoothstep(0.016-blur,0.025+blur,radius));
            dimple=fine*(1.0-smoothstep(0.001,0.006,length(pin-vec2(0.002,0.001))));
            slope+=pin/max(radius,0.001)*(0.49*dent-0.95*nail+0.71*dimple);
        }
    }
    base*=1.0+visible*(vec3(0.37,0.42,0.49)*(seed-0.5)+0.43*growth);
    #if HN_STYLE != 0
        base*=1.0+0.55*grain;
    #endif
    base*=1.0-0.75*gap-0.39*dent;
    base=mix(base,vec3(0.093,0.082,0.070),nail);
    base=clamp(base,0.0,1.0);
    ao*=1.0-0.56*gap-0.27*knot-0.31*(dent-nail)-0.32*dimple;
    float rough=clamp(0.56+0.31*gap+0.23*grain+0.11*knot-0.16*visible*growth,0.35,0.95);
    optical=vec4(mix(vec3(0.036),vec3(0.42,0.39,0.36),nail),mix(rough,0.32+0.17*dimple,nail));
    properties=vec4(nail,mix(0.43+0.39*gap,0.04,nail),0,0);
}

void hnCraftedMaterial(int id,vec3 world,vec3 face,float pixel,inout vec3 base,
                       inout vec3 n,inout float ao,inout vec4 optical,inout vec4 properties) {
    if(optical.a>=0.0) return;
    if(hnMasonry(id)) {
        hnMasonryMaterial(id,world,face,pixel,base,n,ao,optical,properties);
        return;
    }
    vec3 u=abs(face.x)>0.7 ? vec3(0,0,1) : vec3(1,0,0);
    vec3 v=abs(face.y)>0.7 ? vec3(0,0,1) : vec3(0,1,0);
    vec2 uv=vec2(dot(world,u),dot(world,v)), slope;
    if(id==128) hnSetBoards(uv,pixel,base,slope,ao,optical,properties);
    else if(hnCobble(id)) hnSetStone(id,uv,pixel,base,slope,ao,optical,properties);
    else return;
    n=normalize(n-u*slope.x-v*slope.y);
}
