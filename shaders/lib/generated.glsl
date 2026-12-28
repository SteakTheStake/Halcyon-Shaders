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
            // One extra bracket sample for joints narrower than a step.
            // Keep the ordinary terrain march at its original seven layers.
            float span=1.0/7.0;
            if(hnCrafted(id)) {
                span*=0.5;
                float middle=level-span;
                float test=0.5-middle-hnSurfaceHeight(id,start+travel*middle);
                if(test<=0.0) {
                    level=middle;
                    after=test;
                } else before=test;
            }
            level+=after*span/max(1e-6,before-after);
            break;
        }
        before=after;
    }
    vec3 offset=level*ray;
    vec2 screen=vec2(dot(cross(offset,py),area),dot(cross(px,offset),area))/denominator;
    uv=clamp(uv+tx*screen.x+ty*screen.y,mid-halfTile,mid+halfTile);
    return relative+offset;
}

// Use the same dielectric finish when the supplied normal atlas contains
// geometry, AO or height but the specular atlas has no material at this hit.
void hnFamilyFinish(int id,vec3 face,vec3 base,float grain,out vec4 optical,inout vec4 properties) {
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
        rough=id==135 ? 0.94 : 0.85;
        porosity=0.83;
        scatter=id==161 ? 0.08 : 0.13;
        f0=id==135 ? 0.018 : 0.029;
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
    } else if(hnMasonry(id) || id==137) {
        rough=id==169 ? 0.64 : 0.77;
        porosity=id==169 ? 0.32 : 0.68;
    } else if(id==114) {
        rough=0.80;
        f0=0.018;
        porosity=0.82;
        scatter=0.24;
    } else if(id==152 || id==155) {
        rough=id==152 ? 0.65 : 0.81;
        porosity=id==152 ? 0.42 : 0.62;
    }
    optical=vec4(vec3(f0),clamp(rough+grain,0.22,0.985));
    properties=vec4(0.0,porosity,scatter,0.0);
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
    if(id==153) {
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
    }
    // The fine normal already carries the mineral facets and timber fibres.
    // Let their smoother crowns catch a brighter, narrower lobe. Crevices
    // retain water and stay rougher. Keep vegetation on its own finish.
    float cavity=(1.0-smoothstep(0.09,0.54,h))*fine;
    float variation=(0.50-h)*0.19*visible;
    bool hard=id==110 || (id>=126 && id<=129) || id==137 || id==150 || id==151
              || id==152 || id==155 || id==158 || id==160 || id==162 || id==163;
    float polish=0.0;
    if(hard) {
        float facet=clamp(5.0*(1.0-dot(n,face)),0.0,1.0);
        polish=(0.74*b.x+0.26*a.x-0.40*facet-0.37)*fine;
        variation+=0.05*cavity-0.195*polish;
    }
    hnFamilyFinish(id,face,base,variation,optical,properties);
    optical.rgb*=1.0+0.34*polish;
    properties.y=clamp(properties.y-0.19*polish,0.0,1.0);
    ao*=1.0-cavity*(0.046+0.094*properties.y);
}

// Coverage, pigment and texture coordinates belong to the resource pack.
// Finish an otherwise unmapped surface without assuming a full cube or a
// 16-pixel sprite. Leave mapped normals, their AO, and cutout edges intact.
void hnMissingFinish(int id,vec3 relative,vec3 face,float pixel,vec3 base,bool authored,
                     float alpha,inout vec3 n,inout float ao,inout vec4 optical,inout vec4 properties) {
    if(optical.a>=0.0) return;
    if(hnFoliage(id)) {
        float wax=smoothstep(0.02,0.32,base.g);
        bool grass=id==105 || id==194 || id==195;
        bool bloom=hnFlower(id) || id==130 || id==131;
        optical=grass ? vec4(vec3(0.016),0.93-0.045*wax)
               : (bloom ? vec4(vec3(0.021),0.81-0.067*wax)
                        : vec4(vec3(0.029),mix(0.78,0.64,wax)));
        properties.y=grass ? 0.83 : (hnCanopy(id) ? 0.26 : 0.47);
        // Preserve the analytic thickness of sepals and pollen. A flower
        // without a resolved head still needs its default thin-sheet value.
        if(bloom && properties.z<=0.0) properties.z=0.36;
        else if(!bloom) properties.z=max(properties.z,0.18);
        return;
    }
    if(id==106 || id==116) {
        optical=vec4(vec3(id==106 ? 0.019 : 0.041),id==106 ? 0.23 : 0.15);
        properties.z=id==106 ? 0.20 : 0.0;
        return;
    }
    // Only perturb bare, axial, opaque solids. A modelled face with its
    // own bevel, leaf card or authored sprite should keep its original frame.
    float grain=0.0;
    vec3 axis=abs(face);
    if(!authored && alpha>0.99 && max(axis.x,max(axis.y,axis.z))>0.999 && pixel<0.044) {
        vec3 u=axis.x>0.5 ? vec3(0,0,1) : vec3(1,0,0);
        vec3 v=axis.y>0.5 ? vec3(0,0,1) : vec3(0,1,0);
        vec3 p=hnDepthWorld(relative);
        vec3 pore=hnHeightSlope(vec2(dot(p,u),dot(p,v))*14.0);
        float visible=1.0-smoothstep(0.011,0.044,pixel);
        grain=(0.5-pore.x)*visible;
        n=normalize(n-(u*pore.y+v*pore.z)*(hnMetal(id) ? 0.017 : 0.054)*visible);
        ao*=1.0-0.066*max(grain,0.0);
    }
    if(hnMetal(id)) {
        vec3 f0=id==134 ? vec3(0.955,0.638,0.538) : mix(vec3(0.56),base,0.65);
        optical=vec4(f0,0.29+0.16*grain);
        properties.x=1.0;
    } else if(id==124) {
        optical=vec4(vec3(0.046),0.23+0.13*grain);
        properties.z=0.15;
    } else if(id==125 || id==133) {
        optical=vec4(vec3(0.034),0.62+0.18*grain);
        properties.y=0.64;
        properties.z=0.12;
    } else {
        hnFamilyFinish(id,face,base,0.18*grain,optical,properties);
    }
}
