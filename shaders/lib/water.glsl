#ifndef HN_WATER_GLSL
#define HN_WATER_GLSL

#if HN_CURRENT >= 2
    #include "/lib/current.glsl"
#endif

vec2 hnSurfaceCurrent(vec3 pos) {
    vec3 normal = cross(dFdx(pos),dFdy(pos));
    // On y = f(x,z), the upward normal points downhill in xz.
    return normal.xz * sign(normal.y) / max(length(normal),1e-10);
}

// The wave numbers are radians/block. Phase speeds follow sqrt(g*k) in
// the shader's slowed clock. Filter unresolved slopes before reflection.
vec2 hnWaveBand(vec2 p, vec2 k, float phase, float footprint) {
    float k2 = dot(k, k);
    float weight = 1.0 / (1.0 + 0.38 * k2 * footprint * footprint);
    return k * inversesqrt(k2) * (weight * sin(dot(k, p) + phase));
}

// Evaluate two staggered parcels in fixed world axes. Rotating the world
// coordinate by a local flow direction tears the pattern at current bends.
vec3 hnStreamDetail(vec2 tracer,vec2 along,float footprint) {
    float eddy=hnNoise(tracer*2.3+vec2(5.1,3.7));
    vec2 q=tracer+vec2(eddy-0.5,0.5-eddy)*0.26;
    float streaks=mix(hnNoise(q*vec2(9.7,2.1)),hnNoise(q*vec2(2.1,9.7)),along.x*along.x);
    float grit=hnNoise(q*14.2+vec2(0.7,1.9));
    vec2 ripple=hnWaveBand(q,vec2(-6.3,11.5),eddy,footprint)
               +hnWaveBand(q,vec2(13.7,5.7),streaks,footprint);
    return vec3(ripple,0.32*eddy+0.46*streaks+0.22*grit);
}

vec2 hnOrbitalBand(vec2 k,float phase,float footprint,out float crest) {
    float k2=dot(k,k);
    float attenuation=1.0/(1.0+0.43*k2*footprint*footprint);
    float primary=sin(phase);
    // A weak second harmonic gives crests a steeper face while retaining
    // the same propagation direction and distance filtering.
    crest=cos(phase)*attenuation;
    float harmonic=sin(phase*2.0)*(0.23/(1.0+k2*footprint*footprint));
    return k*inversesqrt(k2)*attenuation*(primary+harmonic);
}

vec2 hnShortWavePackets(vec2 p,float t,float footprint) {
    // Interpolate the four nearest wave groups. Each group has its own
    // travel direction and wavelength, with no phase reset as the camera moves.
    const float spacing=2.65;
    vec2 drift=vec2(0.13,-0.082)*t;
    vec2 lattice=(p-drift)/spacing;
    vec2 cell=floor(lattice);
    vec2 blend=smoothstep(vec2(0.0),vec2(1.0),fract(lattice));
    vec2 slope=vec2(0.0);
    for (int y=0;y<2;++y) for (int x=0;x<2;++x) {
        vec2 id=cell+vec2(x,y);
        float seed=hnHash(id+vec2(11.7,43.2));
        float wavelength=hnHash(id+vec2(71.4,19.9));
        float angle=seed*6.2831853;
        float k=mix(3.2,10.8,wavelength);
        vec2 dir=vec2(cos(angle),sin(angle));
        vec2 local=p-drift-id*spacing;
        float phase=dot(local,dir)*k-t*sqrt(2.6*k)+6.2831853*wavelength;
        float weight=(x==0 ? 1.0-blend.x : blend.x)*(y==0 ? 1.0-blend.y : blend.y);
        slope+=dir*(weight*sin(phase)/(1.0+0.5*k*k*footprint*footprint));
    }
    return slope;
}

vec2 hnWaterSlope(vec2 p, float t, float footprint, out float crest) {
    // Crossed groups travel across slowly varying pressure and wind patches.
    // Separate anchors prevent a repeated set of parallel crests in open water.
    float patchMask=hnNoise(p*0.21+vec2(-0.048,0.027)*t);
#if HN_WAVE_LAYERS == 1
    // A single bent front preserves wind variation on the cheapest path.
    vec2 k=vec2(1.39,0.91);
    float head;
    vec2 a=hnOrbitalBand(k,dot(p,k)+3.1*(patchMask-0.5)-1.88*t,footprint,head);
    crest=smoothstep(0.54,0.99,head*(0.36+0.51*patchMask))*smoothstep(0.28,0.72,patchMask);
    return (0.024+0.034*patchMask)*a*HN_WAVE_STRENGTH;
#else
    float crosswind=hnNoise(vec2(-p.y,p.x)*0.31+vec2(0.032,0.041)*t+17.3);
    vec2 flowWarp=vec2(patchMask-0.5,crosswind-0.5)*2.4;
    vec2 q=p+flowWarp;
    vec2 swellK=vec2(1.39,0.91);
    vec2 crossK=vec2(-1.11,1.74);
    float headA,headB;
    vec2 a=hnOrbitalBand(swellK,dot(q,swellK)-1.88*t,footprint,headA);
    vec2 b=hnOrbitalBand(crossK,dot(p-flowWarp*0.74,crossK)-2.09*t+1.2,footprint,headB);
    vec2 slope=(0.018+0.026*patchMask)*a+(0.013+0.027*crosswind)*b;
    #if HN_WAVE_LAYERS >= 4
        slope+=hnShortWavePackets(p,t,footprint)*(0.042+0.047*crosswind);
    #endif
    vec2 chop=q+0.24*a.yx+0.18*b;
    float chopCrest=0.0;
#if HN_WAVE_LAYERS >= 3
    vec2 chopK=vec2(3.44,-4.70);
    slope+=(0.016+0.021*patchMask)*hnOrbitalBand(chopK,dot(chop,chopK)-3.11*t,footprint,chopCrest);
#endif
#if HN_WAVE_LAYERS >= 4
    slope+=0.025*hnWaveBand(chop,vec2(-6.21,-6.88),-3.84*t+1.8*crosswind,footprint);
#endif
#if HN_WAVE_LAYERS >= 5
    slope+=0.021*hnWaveBand(p+flowWarp*0.45,vec2(11.7,-7.25),-4.72*t+headB,footprint);
#endif
#if HN_WAVE_LAYERS >= 6
    slope+=0.014*hnWaveBand(p-flowWarp*0.5,vec2(-21.2,16.8),-6.56*t+headA,footprint);
#endif
#if HN_WAVE_LAYERS >= 7
    // Short waves gather in patches on opposing swell faces. Taper the
    // extra bands before the screen or the selected surface grid aliases.
    float shortWeight=1.0-smoothstep(0.028,0.045,footprint);
    slope+=(0.007+0.008*patchMask)*shortWeight*
           hnWaveBand(p+0.18*flowWarp,vec2(32.1,14.4),-7.48*t+headB,footprint);
#endif
#if HN_WAVE_LAYERS >= 8
    float crossWeight=1.0-smoothstep(0.022,0.036,footprint);
    slope+=(0.006+0.006*crosswind)*crossWeight*
           hnWaveBand(p-0.13*flowWarp,vec2(-12.7,41.2),-8.31*t+headA,footprint);
#endif
    float packet=max(headA*(0.36+0.51*patchMask),headB*(0.33+0.49*crosswind));
    crest=smoothstep(0.54,0.99,packet+0.25*chopCrest)*smoothstep(0.28,0.72,patchMask);
    return slope*HN_WAVE_STRENGTH;
#endif
}

// Unpolarized dielectric Fresnel. eta is the incident IOR divided by
// the outgoing IOR. Return the transmitted cosine for Snell's law.
float hnLiquidFresnel(float c, float eta, out float ct) {
    float d = 1.0 - eta*eta*(1.0-c*c);
    ct = sqrt(max(0.0,d));
    if (d<=0.0) return 1.0;
    float rs = (eta*c-ct)/(eta*c+ct);
    float rp = (c-eta*ct)/(c+eta*ct);
    return 0.5*(rs*rs+rp*rp);
}

// GGX sun glitter with correlated Smith masking. The remaining short
// waves and solar disc broaden the lobe when individual ripples vanish.
float hnGlitter(vec3 eye, vec3 n, vec3 key, float nv, float width) {
    float nl = dot(n,key);
    if (nl<=0.0 || nv<=0.0) return 0.0;
    vec3 h = (eye+key)*inversesqrt(max(dot(eye+key,eye+key),1e-8));
    float nh = clamp(dot(n,h),0.0,1.0);
    float unused;
    float f = hnLiquidFresnel(clamp(dot(eye,h),0.0,1.0),1.0/1.333,unused);
    float a2 = width*width;
    float q = 1.0-(1.0-a2)*nh*nh;
    float denom = nl*sqrt(a2+(1.0-a2)*nv*nv) + nv*sqrt(a2+(1.0-a2)*nl*nl);
    float lobe = f*a2*nl/(2.0*q*q*max(1e-5,denom));
    // Bound the light carried by a single grid cell at a grazing angle.
    return lobe/(1.0+0.14*lobe);
}

vec3 hnWaterBed(ivec2 pixel, vec2 pixelSize) {
    float z = texelFetch(depthtex1, pixel, 0).r;
    vec2 ndc = (vec2(pixel) + 0.5) * pixelSize * 2.0 - 1.0;
    vec4 view = gbufferProjectionInverse * vec4(ndc, 2.0 * z - 1.0, 1.0);
    return view.xyz / max(view.w, 0.00001);
}

// Approximate the local bed by a plane parallel to the interface. Project
// the bent ray onto that plane. Limit the offset where the screen lacks
// enough depth information, e.g. below the horizon and at occluders.
void hnBend(vec3 face, vec3 surface, vec3 ray, vec2 uv, ivec2 size,
            inout ivec2 pixel, inout vec3 bed) {
    vec3 nv = mat3(gbufferModelView)*face;
    vec3 r = mat3(gbufferModelView)*ray;
    float height = dot(surface-bed,nv);
    if (height<=0.005 || r.z>=-0.03) return;
    float travel = min(height/max(-dot(nv,r),0.08),14.0);
    vec3 hit = surface + travel*r;
    vec2 focal = 0.5/vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
    vec2 delta = 0.5 - focal*hit.xy/hit.z - uv;
    vec2 border = min(uv,1.0-uv);
    float limit = min(0.048,0.82*min(border.x,border.y));
    delta *= limit * inversesqrt(max(limit*limit+dot(delta,delta),1e-9));
    ivec2 samplePixel = clamp(ivec2((uv+delta)*vec2(size)),ivec2(0),size-1);
    if (any(notEqual(samplePixel,pixel))) {
        vec3 candidate = hnWaterBed(samplePixel,1.0/vec2(size));
        float depth = dot(surface-candidate,nv);
        // Reject foreground objects and colours from the wrong side.
        if (candidate.z<surface.z-0.01 && depth>0.002) {
            bed = candidate;
            pixel = samplePixel;
        }
    }
}

#include "/lib/swell.glsl"
#include "/lib/surf.glsl"
#include "/lib/caustics.glsl"
#include "/lib/impacts.glsl"

// Negative divergence of the horizontal orbit measures how rapidly
// neighboring water parcels bunch up. This distinguishes a curling ridge
// from a high, broad shoulder where little foam should form.
float hnSeaCompression(mat2 shear,float gain) {
    float convergence=-(shear[0][0]+shear[1][1])/max(gain,0.001);
    return smoothstep(0.004,0.068,convergence);
}

vec3 hnSwellScatter(float lift,float compression,float faceLight,float backLight,
                    vec3 diffuse,vec3 beam) {
    // Diffuse skylight still reaches the thin shoulders in heavy rain.
    // Forward scattering through the lip needs a visible key light.
    float lip=smoothstep(0.36,0.96,lift)*(0.66+0.34*compression);
    vec3 body=mix(vec3(0.002,0.026,0.038),vec3(0.009,0.170,0.142),lift);
    body=mix(body,vec3(0.033,0.407,0.243),lip);
    vec3 scatter=body*(diffuse*(0.66+0.63*lift)+beam*(0.13+0.45*faceLight));
    return scatter+beam*vec3(0.117,0.61,0.328)*(lip*backLight);
}

float hnGlitterWidth(float wind,float rain,float footprint,float resolvedSea) {
    float width=0.035+0.013*wind+0.043*rain+0.052*smoothstep(0.08,0.8,footprint);
    // A resolved ripple already spreads the reflected sun over the sea.
    // Restore the broad lobe as the pixel or surface grid hides the ripple.
    float detail=1.0-smoothstep(0.032,0.16,footprint);
    return mix(width,0.030+0.024*rain,detail*resolvedSea);
}

// At grazing incidence, unresolved slopes can point the reflected ray
// into the submerged bed. Compress only steep or back-facing facets.
// For n=normalize(face+s) the outgoing cosine has the sign of
// c*(1-dot(s,s)) + 2*dot(s,eye). Keep the latter term above -0.8*c
// and dot(s,s) below 0.125. This works on either side of the interface.
vec3 hnLiquidNormal(vec3 face,vec3 eye,vec3 slope) {
    float c=max(dot(face,eye),0.0);
    slope-=face*dot(face,slope);
    slope*=smoothstep(0.0,0.15,c);
    float retreat=max(0.0,-dot(slope,eye))*2.5/max(c,0.00001);
    float scale=inversesqrt(1.0+retreat*retreat+8.0*dot(slope,slope));
    return normalize(face+slope*scale);
}

#if defined HN_OVERWORLD && HN_PLANKTON == 1
// Each disturbed patch has a dim, blue scattering volume. Resolved cells
// flare cyan-white inside the moving foam. Track the same displaced parcel
// throughout a wave and average away the glints once they become subpixel.
vec3 hnLuminousWake(vec2 parcel,float footprint,float night,float sky,float stress) {
    float activity=night*sky*sky*stress*(1.0-smoothstep(0.055,0.24,footprint));
    if(activity<=0.0001) return vec3(0.0);
    float patchiness=hnNoise(parcel*0.44);
    float colony=hnNoise(parcel*2.61+patchiness*0.92);
    float mass=smoothstep(0.26,0.80,0.62*patchiness+0.38*colony);
    vec3 glow=vec3(0.004,0.196,0.655)*(0.14+mass);
    float detail=1.0-smoothstep(0.013,0.064,footprint);
    if(detail>0.0) {
        vec2 q=mat2(7.2,5.1,-5.1,7.2)*parcel+colony;
        vec2 id=floor(q);
        float seed=hnHash(id);
        vec2 delta=fract(q)-0.5-0.49*(vec2(seed,hnHash(id+14.72))-0.5);
        float blur=1.0+7800.0*footprint*footprint;
        float speck=exp2(-114.0*dot(delta,delta)/blur)/blur;
        glow+=vec3(0.67,2.17,3.27)*(detail*mass*speck*(0.4+2.8*seed));
    }
    return glow*activity;
}
#endif

vec3 hnWaterMesh(vec3 pos, vec3 normal, vec3 biome, vec2 light, vec3 sun,
             float shadow, vec2 uv, float time, float rain, bool underwater, bool flowingMaterial,
             vec2 surfaceCurrent, vec4 meshSlope, vec3 restPos, out float spraySeed) {
    spraySeed=0.0;
    vec3 eye = -normalize(pos);
    vec3 face = dot(normal, eye) < 0.0 ? -normal : normal;
    // A displaced crest can rise above a dry camera. Its upper surface
    // still borders air even when the line of sight points upwards.
    if(abs(normal.y)>0.72) face=vec3(0.0,underwater ? -1.0 : 1.0,0.0);
    float top = smoothstep(0.48, 0.97, face.y);
    float wall = 1.0 - smoothstep(0.48, 0.97, abs(face.y));
    vec3 world = hnEffectPos(restPos);
    vec3 u = abs(face.x) > 0.72 ? vec3(0, 0, 1) : vec3(1, 0, 0);
    vec3 v = wall > 0.5 ? vec3(0, 1, 0) : vec3(0, 0, 1);
    vec2 p = vec2(dot(world, u), dot(world, v));
    vec2 current = vec2(0.0);
    float shear = 0.0;
    float impact = 0.0;
    float bubblesUp = 0.0;
#if HN_CURRENT > 0
    if (flowingMaterial && top > 0.8) {
        current = surfaceCurrent * (2.25 * smoothstep(0.012,0.07,length(surfaceCurrent)));
    }
#endif
#if HN_CURRENT >= 2
    vec3 local=restPos+fract(cameraPosition);
    ivec3 cell=ivec3(floor(local-vec3(0.0,0.016,0.0)))+ivec3(32,16,32);
    vec2 offset=fract(local.xz);
    #if HN_SURFACE_GRID > 0
        offset=(floor(offset*float(HN_SURFACE_GRID))+0.5)/float(HN_SURFACE_GRID);
    #endif
    float level=0.0;
    if(top>0.8) {
        int events;
        vec4 center=hnStreamCell(cell,events);
        bool column=!flowingMaterial || (events & 16)!=0;
        #if HN_CURRENT == 3
            return hnFlowSurvey(center,fract(local.xz),!column);
        #endif
        impact=hnFallImpact(events,offset);
        if(column) bubblesUp=1.0-smoothstep(0.22,0.50,length(offset-0.5));
        // Unknown cells retain surface motion. A valid stationary cell
        // suppresses it, including on the slanted face of a blocked pool.
        if(flowingMaterial && center.w>0.0) {
            level=center.w;
            vec3 stream=hnStreamSample(cell,offset,center,impact);
            float inside=1.0-smoothstep(24.0,31.0,max(abs(restPos.x),abs(restPos.z)));
            inside*=1.0-smoothstep(12.0,15.0,abs(restPos.y));
            current=mix(current,stream.xy,inside);
            shear=stream.z*inside;
        }
    }
#endif
    float footprint = max(length(dFdx(pos)), length(dFdy(pos)));
    float waveFilter = footprint;
#if HN_SURFACE_GRID > 0
    waveFilter = max(waveFilter,0.50/float(HN_SURFACE_GRID));
#endif
    // Swell gives way to short, sheltered ripples in caves and marshes.
    float marsh = smoothstep(-0.09,0.18,biome.g-biome.b);
    float wind = smoothstep(0.20,0.97,light.y) * (1.0-0.49*marsh);
    #if HN_BIOME_AIR == 1
        vec3 waterType=hnWaterTintWeights(biome);
        wind*=1.0-0.56*waterType.z;
    #endif
    wind = mix(wind,1.0,wall);
    // Transport the shorter waves in rest coordinates. Out past the
    // displaced mesh its analytic slope carries on across the open sea.
    float exposure=abs(face.y)*hnSwellExposure(restPos.y+cameraPosition.y)
                  *(1.0-smoothstep(0.03,0.40,length(current)));
    vec2 orbit;
    mat2 swellShear;
    vec3 swell=hnMeshWave(p,time,rain,orbit,swellShear);
    float gain=hnSwellGain(rain);
    float head=clamp(0.28+1.09*swell.z/max(gain,0.001),0.0,1.0);
    float compression=hnSeaCompression(swellShear,gain);
    float offshore=(1.0-0.81*meshSlope.w)*(1.0-smoothstep(0.22,1.60,footprint));
    // Shading-only waves at the horizon cover many pixels in the
    // longitudinal direction. Dissolve their slopes into the sky.
    float grazing=1.0-smoothstep(0.03,0.22,abs(eye.y));
    offshore*=1.0-0.83*grazing*smoothstep(23.0,61.0,length(restPos.xz));
    vec2 tilt=meshSlope.xy+swell.xy*((1.0-meshSlope.z)*0.80*offshore*wind*exposure);
    vec2 flow = p * vec2(1.0+wall,1.0-0.65*wall);
    flow.y += time * wall * 1.35;
    vec2 bankRipples = hnWaveBand(flow,vec2(10.32,5.11),-1.85*time,waveFilter);
#if HN_WAVE_LAYERS >= 2
    bankRipples+=hnWaveBand(flow,vec2(-7.23,14.58),-2.63*time,waveFilter);
    bankRipples+=0.55*hnWaveBand(flow,vec2(-4.2,-8.8),-1.51*time,waveFilter);
#endif
    float crest;
    vec2 slope = mix(0.013*HN_WAVE_STRENGTH*bankRipples,
                     hnWaterSlope(flow,time,waveFilter,crest),wind);
    slope *= 1.0 + rain*wind*0.62;
    slope+=hnCapillaries(flow,time,waveFilter,tilt,wind*abs(face.y))
          *min(HN_WAVE_STRENGTH,1.3)*(0.94+0.47*rain);
    float rainfall = rain*smoothstep(0.90,1.0,light.y)*smoothstep(0.92,1.0,abs(face.y));
    float rainFlecks=0.0;
    if (rainfall>0.0 && HN_WAVE_STRENGTH>0.0) {
        slope += hnRainImpact(world.xz,time,waveFilter,rainFlecks)*rainfall*min(1.0,HN_WAVE_STRENGTH);
    }
    float resolved=1.0-smoothstep(0.055,0.24,footprint);
    float churn=max(impact,bubblesUp)*resolved;
    float aeration=0.0;
    if(churn>0.001) {
        float burst=hnNoise(p*4.6+vec2(-0.77,1.53)*time);
        float spume=hnNoise(p*13.0+vec2(0.85,-1.15)*time+burst);
        float cells=0.57*burst+0.43*spume;
        aeration=churn*(0.14+0.84*smoothstep(0.31,0.71,cells+0.13*impact));
        slope+=churn*HN_WAVE_STRENGTH*0.16*vec2(burst-0.5,spume-0.5);
    }
    float speed=length(current);
    float currentDetail=smoothstep(0.015,0.16,speed)*resolved;
    float froth=0.0;
    if(currentDetail>0.0) {
        vec2 dir=current/speed;
        vec2 phase=fract(vec2(0.0,0.5)+time*0.94);
        vec2 v=current*min(0.97,0.82/speed);
        vec2 first=v*phase.x, second=v*phase.y;
        #if HN_CURRENT >= 2
            first=hnStreamTrace(cell,offset,level,first);
            second=hnStreamTrace(cell,offset,level,second);
        #endif
        vec3 parcel=mix(hnStreamDetail(p-first,dir,waveFilter),
                        hnStreamDetail(p-second,dir,waveFilter),abs(2.0*phase.x-1.0));
        slope+=parcel.xy*(0.031+0.044*shear)*HN_WAVE_STRENGTH*currentDetail;
        froth=parcel.z;
    }
    vec3 ripple = u*slope.x + v*slope.y;
    vec3 swellNormal=normalize(face+(underwater ? 1.0 : -1.0)*vec3(tilt.x,0.0,tilt.y));
    swellNormal=normalize(swellNormal+eye*max(0.0,0.035-dot(swellNormal,eye)));
    vec3 n = hnLiquidNormal(swellNormal,eye,underwater ? -ripple : ripple);
    float cosine = clamp(dot(eye,n),0.0,1.0);
    float eta = underwater ? 1.333 : 1.0/1.333;
    float ct;
    float fresnel = hnLiquidFresnel(cosine,eta,ct);
    vec3 ray = reflect(-eye,n);
    ivec2 size = textureSize(depthtex1,0);
    ivec2 pixel = clamp(ivec2(uv*vec2(size)),ivec2(0),size-1);
    vec3 surface = (gbufferModelView*vec4(pos,1.0)).xyz;
    vec3 bed = hnWaterBed(pixel,1.0/vec2(size));
    #if HN_DISPERSION == 1
        ivec2 straightPixel=pixel;
        vec3 straightBed=bed;
    #endif
    float contact = length(bed-surface);
    if (ct>0.0) {
        vec3 transmitted = -eta*eye + (eta*cosine-ct)*n;
        hnBend(face,surface,transmitted,uv,size,pixel,bed);
    }
    vec3 scene = texelFetch(colortex4,pixel,0).rgb;
    #if HN_DISPERSION == 1
        // Follow the same occlusion rules at each wavelength. Drop the
        // split at silhouettes and near total internal reflection.
        if(ct>0.18 && contact>0.06 && any(notEqual(straightPixel,pixel))) {
            for(int i=0;i<2;++i) {
                float index=i==0 ? 1.331 : 1.340;
                vec3 bent=refract(-eye,n,underwater ? index : 1.0/index);
                ivec2 dest=straightPixel;
                vec3 candidate=straightBed;
                hnBend(face,surface,bent,uv,size,dest,candidate);
                if(abs(candidate.z-bed.z)<max(0.03,0.018*abs(bed.z)) &&
                   all(lessThanEqual(abs(dest-pixel),ivec2(3)))) {
                    scene[i*2]=texelFetch(colortex4,dest,0)[i*2];
                }
            }
        }
    #endif
    float path = min(length(bed-surface),64.0);
    float optical = path*(1.0+0.72*marsh)/HN_WATER_CLARITY;

    float sky = light.y*light.y;
    float direct = shadow*smoothstep(0.39,0.95,light.y);
    vec3 key = sun.y>=0.0 ? sun : -sun;
    vec3 beam = hnDirectLight(sun,rain)*direct*sqrt(HN_LIGHT_CONTRAST);
    vec3 diffuse = hnSkyFill(sun,rain)*sky + hnBlockLight(light.x);
    vec3 illumination = diffuse + beam*(0.53*max(dot(face,key),0.0));
    vec3 dye = hnLinear(clamp(biome,0.0,1.0));
    vec3 lagoon = mix(vec3(0.016,0.319,0.334),dye,0.25);
    lagoon = mix(lagoon,vec3(0.095,0.227,0.133),0.65*marsh);
    #if HN_BIOME_AIR == 1
        lagoon=hnLocalWaterColor(lagoon,waterType);
    #endif
    #if defined HN_OVERWORLD && HN_PLANKTON == 1
        float night=(1.0-smoothstep(-0.21,-0.025,sun.y))*smoothstep(0.55,0.96,abs(face.y));
        float wake=max(aeration,max(currentDetail*froth*max(shear,0.25),rainFlecks*rainfall));
        float surf=exposure*wind*min(1.0,HN_WAVE_STRENGTH)*smoothstep(0.37,0.93,head*compression);
    #endif

    if (underwater) {
        // Above the critical angle all outgoing light is reflected. Do
        // not reuse the hidden sky as a fallback when the trace misses.
        vec3 underside = lagoon*diffuse*0.68;
        if (fresnel>0.028 && face.y<-0.5) {
            vec4 trace = hnTrace(colortex4,surface,ray);
            underside = mix(underside,trace.rgb*vec3(0.34,0.75,0.86),trace.a*0.82);
        }
        vec3 below=mix(scene,underside,fresnel);
        #if defined HN_OVERWORLD && HN_PLANKTON == 1
            below+=hnLuminousWake(p+orbit,waveFilter,night,sky,max(wake,0.40*surf));
        #endif
        return below;
    }

    vec3 bedOffset=transpose(mat3(gbufferModelView))*(bed-surface);
    float depth=max(0.0,-bedOffset.y);
    float sea=top*exposure*smoothstep(1.8,7.5,optical);
    float shelf=mix(0.12,1.0,smoothstep(0.6,3.8,depth));
    float coast=meshSlope.w*top*exposure*mix(0.38,1.0,shelf);
    float breakerHead=mix(head,compression,0.34);
    vec3 foamState=hnSeaFoam(p,time,waveFilter,tilt,breakerHead,crest,coast,sea*shelf,wind,rain);
    spraySeed=foamState.z*meshSlope.z*(0.45+0.55*foamState.x);
    float floorLight = top*min(1.0,hnLuma(beam))*max(sun.y,0.0)
                     * (1.0-smoothstep(1.25,7.5,optical))
                     * (1.0-smoothstep(0.06,0.23,footprint));
    if (floorLight>0.001) {
        scene *= 1.0 + hnReceiverLight(pos+bedOffset,time)*floorLight*0.72;
    }
    vec3 extinction = vec3(0.63,0.223,0.155)*(1.12-0.36*dye);
    #if HN_BIOME_AIR == 1
        extinction*=hnWaterAttenuation(waterType);
    #endif
    // Thin layers still filter the bed, even when the depth gap vanishes.
    float film = (0.10+0.17*(1.0-wind))*top;
    vec3 transmission = exp(-extinction*(optical+film));
    vec3 deep = lagoon*vec3(0.17,0.155,0.30);
    vec3 volume = mix(deep,lagoon,exp(-0.157*optical))*illumination;
    // Troughs see little sky. Light entering the thinner lip scatters
    // forward, especially towards a low sun behind the wave.
    float faceLight=clamp(dot(swellNormal,key),0.0,1.0);
    float backLight=pow(max(dot(-eye,key),0.0),4.0);
    float lift=head*min(gain,1.0)*offshore;
    float openSea=sea*wind*min(1.0,gain);
    vec3 scatter=hnSwellScatter(lift,compression,faceLight,backLight,diffuse,beam);
    volume=mix(volume,scatter,openSea);
    volume+=vec3(0.078,0.294,0.241)*illumination*foamState.y;
    vec3 color = mix(volume,scene,transmission);

    if (wall>0.0) {
        // Aerated ribbons descend at two speeds with independent fine spray.
        float run = p.y+time*3.3;
        float bend = hnNoise(vec2(p.x*2.5,run*0.72));
        float threads = hnNoise(vec2(p.x*8.5+0.55*bend,run*1.27));
        float spray = hnNoise(vec2(p.x*15.0-0.72*bend,(p.y+time*4.7)*3.05));
        float streak = smoothstep(0.41,0.90,0.57*threads+0.27*spray+0.16*bend);
        float coverage = wall*(0.11+0.58*streak)
                       * (1.0-0.76*smoothstep(0.028,0.16,footprint));
        vec3 scattering = illumination+0.14*beam*max(key.y,0.0);
        color = mix(color,vec3(0.57,0.86,0.97)*scattering,coverage);
    }

    // The sky provides the missing incident hemisphere. Confidence only
    // chooses the source. Fresnel alone sets the reflection fraction.
    bool tracing=fresnel>0.022 && top>0.0;
    vec4 trace=vec4(0.0);
    if (tracing) trace=hnTrace(colortex4,surface,ray);
    float traceWeight=trace.a*smoothstep(0.022,0.038,fresnel);
    vec3 reflected=trace.rgb;
    // A fully covered hit replaces the environment. Keep the full bank and
    // cloud evaluation for partial hits, including the screen-edge fade.
    if (traceWeight<1.0) {
        float access=sky*(0.045+top*0.955);
        vec3 fallback=diffuse*vec3(0.055,0.078,0.098)*(1.0-access);
        if (access>0.001) {
            float skyView=mix(1.0,smoothstep(-0.055,0.11,ray.y),top);
            vec3 incoming=volume;
            if (skyView>0.0) {
                vec3 skyLight=hnSky(ray,sun,rain,time,cameraPosition+pos,true);
                incoming=mix(volume,skyLight*(0.62+0.38*shadow),skyView);
            }
            fallback+=incoming*access;
        }
        #if HN_LOCAL_REFLECTIONS == 1
            if(tracing && trace.a<0.99) {
                vec4 probe=hnLocalReflection(pos+n*0.045,ray,0.075);
                fallback=mix(fallback,probe.rgb,probe.a);
            }
        #endif
        reflected=mix(fallback,trace.rgb,traceWeight);
    }
    color = mix(color,reflected,fresnel);
    float width=hnGlitterWidth(wind,rain,waveFilter,openSea*min(1.0,HN_CAPILLARY));
    color += beam*(top*hnGlitter(eye,n,key,cosine,width));

    float edge = (1.0-smoothstep(0.046,0.52,contact))*top;
    // Separate the drifting banks of foam from short-lived wakes at
    // pilings, waterfall impacts and individual raindrop splashes.
    vec3 whiteWater=vec3(0.91,0.97,0.98)*(diffuse*(1.30+0.83*rain)
                    +beam*(0.42+0.30*faceLight+0.19*foamState.z));
    color=mix(color,whiteWater,foamState.x);
    float currentFoam=currentDetail*smoothstep(0.09,0.53,speed);
    float spray=max(aeration,rainFlecks*rainfall*top);
    if (edge+currentFoam+spray+shear*resolved>0.001) {
        vec2 drift = p + 0.19*slope + vec2(-0.12,0.05)*time;
        float ribbons=hnNoise(drift*1.41+vec2(0.023,-0.018)*time);
        float clump=hnNoise(drift*3.7+vec2(ribbons-0.5,0.5-ribbons)*1.8);
        float bubbles = hnNoise(drift*12.1+vec2(0.19,-0.31)*time);
        float foam = smoothstep(0.45,0.77,0.55*clump+0.45*bubbles+0.115*edge);
        float coverage = edge*0.59*foam;
        float trails=smoothstep(0.54-0.095*shear,0.74,froth);
        float boil=smoothstep(0.46,0.75,0.34*ribbons+0.66*bubbles);
        float trailFoam=(0.43+0.40*shear)*currentFoam*trails+0.69*shear*resolved*boil;
        coverage=max(coverage,max(min(trailFoam,0.92),spray));
        #if defined HN_OVERWORLD && HN_PLANKTON == 1
            wake=max(wake,coverage*max(currentFoam,surf));
        #endif
        color = mix(color,vec3(0.78,0.91,0.92)*illumination,coverage);
    }
    #if defined HN_OVERWORLD && HN_PLANKTON == 1
        // Breakers illuminate a narrow filament with a softer body just below.
        float front=surf*(0.19*shelf+1.12*foamState.x+0.43*foamState.y);
        color+=hnLuminousWake(p+orbit,waveFilter,night,sky,max(wake,front));
    #endif
    return color;
}

vec3 hnWater(vec3 pos, vec3 normal, vec3 biome, vec2 light, vec3 sun,
             float shadow, vec2 uv, float time, float rain, bool underwater,
             bool flowingMaterial, vec2 current) {
    float spraySeed;
    return hnWaterMesh(pos,normal,biome,light,sun,shadow,uv,time,rain,underwater,
                       flowingMaterial,current,vec4(0.0),pos,spraySeed);
}

#endif
