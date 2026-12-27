// Trace the low-frequency surface in its own plane. The pigment, normal
// and pore masks all follow the same hit. Fragment derivatives are taken
// by the caller before discard. Fade the travel to zero at tile boundaries.
vec3 hnParallax(int id,vec3 relative,vec3 face,float pixel,vec2 mid,vec2 halfTile,
                vec3 px,vec3 py,vec2 tx,vec2 ty,inout vec2 uv) {
    float fade=hnDepthFade(relative,uv,mid,halfTile)*(1.0-smoothstep(0.006,0.022,pixel));
    vec3 eye=-relative*inversesqrt(max(1e-6,dot(relative,relative)));
    float angle=dot(eye,face);
    vec3 area=cross(px,py);
    float denominator=dot(area,area);
    if(fade<0.001 || angle<0.055 || angle>0.9995 || denominator<1e-19) return relative;
    float extent=hnDepthScale(id)*fade*smoothstep(0.055,0.22,angle);
    vec3 ray=(angle*face-eye)*(extent/max(0.29,angle));
    vec2 start=hnDepthPlane(id,hnDepthWorld(relative),face);
    vec2 travel=hnDepthPlane(id,ray,face);
    // Center relief on the geometric plane, like the mesh path.
    float level=-0.5;
    float before=1.0-hnSurfaceHeight(id,start+travel*level);
    for(int stepIndex=1;stepIndex<=7;stepIndex++) {
        level=float(stepIndex)/7.0-0.5;
        float after=0.5-level-hnSurfaceHeight(id,start+travel*level);
        if(after<=0.0) {
            level+=after/(7.0*max(1e-6,before-after));
            break;
        }
        before=after;
    }
    vec3 offset=level*ray;
    vec2 screen=vec2(dot(cross(offset,py),area),dot(cross(px,offset),area))/denominator;
    uv=clamp(uv+tx*screen.x+ty*screen.y,mid-halfTile,mid+halfTile);
    return relative+offset;
}

// Resolve the same optical quantities as a decoded LabPBR material in
// linear light. Preserve authored maps and the special snow / ice paths.
void hnGeneratedMaterial(int id,vec3 relative,vec3 face,float pixel,inout vec3 base,
                         inout vec3 n,inout float ao,inout vec4 optical,inout vec4 properties) {
    if(optical.a>=0.0) return;
    vec3 p=hnDepthWorld(relative);
    vec2 q=hnDepthPlane(id,p,face);
    vec3 a=hnHeightSlope(q);
    vec3 b=hnHeightSlope(q*2.18+vec2(a.x,-a.x)*0.58);
    float h=0.64*a.x+0.36*b.x;
    float fine=1.0-smoothstep(0.014,0.066,pixel);
    float visible=1.0-smoothstep(0.065,0.23,pixel);
    vec2 grad=(0.64+0.36*0.58*(b.y-b.z))*a.yz+0.36*2.18*b.yz;
    float t=clamp((h-0.08)/0.85,0.0,1.0);
    grad*=6.0*t*(1.0-t)/0.85;
    vec3 slope=vec3(dot(grad,hnDepthPlane(id,vec3(1,0,0),face)),
                    dot(grad,hnDepthPlane(id,vec3(0,1,0),face)),
                    dot(grad,hnDepthPlane(id,vec3(0,0,1),face)));
    n=normalize(n-visible*hnDepthScale(id)*slope);
    float rough=0.74;
    float porosity=0.56;
    float scatter=0.0;
    float f0=0.042;
    if(hnTimberBlock(id) || id==128 || id==162) {
        bool rind=hnBark(id) && abs(dot(face,hnTrunkAxis(id)))<0.5;
        rough=rind ? 0.86 : 0.59;
        porosity=rind ? 0.89 : 0.46;
        f0=0.036;
    } else if(id==135 || id==159 || id==161) {
        rough=0.85;
        porosity=0.83;
        scatter=id==161 ? 0.08 : 0.13;
        f0=0.029;
    } else if(id==111 || id==156 || id==164) {
        rough=0.79;
        porosity=0.85;
        scatter=0.035;
    } else if(id==136 || id==154 || id==157 || id==112) {
        rough=id==154 ? 0.74 : 0.90;
        porosity=0.92;
    } else if(id==151 || id==158 || id==160) {
        rough=id==158 ? 0.33 : (id==151 ? 0.40 : 0.54);
        porosity=0.17;
        f0=id==160 ? 0.055 : 0.043;
        scatter=id==158 ? 0.085 : 0.0;
    } else if(id==150 || id==163) {
        // The diffuse matrix stays rough. Exposed colored inclusions
        // catch the key light without turning a whole ore block metallic.
        float chroma=max(max(base.r,base.g),base.b)-min(min(base.r,base.g),base.b);
        float vein=smoothstep(0.048,0.205,chroma);
        rough=mix(0.77,0.36,vein);
        porosity=mix(0.64,0.18,vein);
        f0=mix(0.041,0.098,vein);
    } else if(id==153) {
        rough=0.93;
        porosity=0.94;
        scatter=0.26;
        f0=0.026;
        float closeFade=1.0-smoothstep(0.003,0.010,pixel);
        if(closeFade>0.0) {
            vec3 u=abs(face.x)>0.5 ? vec3(0,0,1) : vec3(1,0,0);
            vec3 v=abs(face.y)>0.5 ? vec3(0,0,1) : vec3(0,1,0);
            vec2 threadUV=vec2(dot(p,u),dot(p,v));
            vec2 fuzz=vec2(hnNoise(threadUV*vec2(29,11)),hnNoise(threadUV*vec2(12,36)));
            vec2 phase=threadUV*vec2(288.0,245.0)+fuzz*3.9+1.7*b.x;
            vec2 thread=sin(phase);
            base*=1.0+closeFade*(0.11*thread.x*thread.y+0.24*(fuzz.x+fuzz.y-1.0));
            vec2 fibre=cos(phase)*thread.yx;
            n=normalize(n-0.12*closeFade*(u*fibre.x+v*fibre.y));
        }
    } else if(id==152 || id==155) {
        rough=id==152 ? 0.65 : 0.81;
        porosity=id==152 ? 0.42 : 0.62;
    }
    float cavity=(1.0-smoothstep(0.09,0.54,h))*fine;
    ao*=1.0-cavity*(0.046+0.094*porosity);
    optical=vec4(vec3(f0),clamp(rough+(0.50-h)*0.18*visible,0.22,0.985));
    properties=vec4(0.0,porosity,scatter,0.0);
}
