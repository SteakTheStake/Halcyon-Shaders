#include "/lib/transmission.glsl"
#if defined HN_END && HN_ORBIT == 1
    #include "/lib/orbit.glsl"
#endif
#ifdef HN_OVERWORLD
    #include "/lib/caustics.glsl"
    #if HN_LAMPLIGHT == 1 && defined HN_TERRAIN
        #include "/lib/local_light.glsl"
    #endif
#endif

// Isotropic GGX with a height-correlated Smith visibility term. The key
// stores irradiance / pi, so pi cancels against the NDF normalization.
vec3 hnSpecular(vec3 n,vec3 v,vec3 l,float roughness,vec3 f0) {
    float nl=max(dot(n,l),0.0);
    float nv=max(dot(n,v),0.001);
    vec3 sumDir=l+v;
    vec3 h=sumDir*inversesqrt(max(dot(sumDir,sumDir),1e-6));
    float nh=clamp(dot(n,h),0.0,1.0);
    float vh=clamp(dot(v,h),0.0,1.0);
    float a=roughness*roughness;
    float a2=a*a;
    float d=1.0-nh*nh*(1.0-a2);
    float dist=a2/max(d*d,1e-7);
    float masking=nl*sqrt(a2+(1.0-a2)*nv*nv)+nv*sqrt(a2+(1.0-a2)*nl*nl);
    vec3 fresnel=f0+(1.0-f0)*pow(1.0-vh,5.0);
    return fresnel*(nl*0.5*dist/max(masking,1e-5));
}

float hnFilm(vec3 relative,float skylight,float rain) {
    vec3 p=hnEffectPos(relative);
    float broad=hnNoise(0.62*p.xz+0.17*p.y);
    float pores=hnNoise(5.43*p.xz-0.65*p.y);
    float film=smoothstep(0.26,0.74,broad*0.76+pores*0.24);
    return rain*smoothstep(0.76,0.99,skylight)*(0.32+0.68*film);
}

bool hnMolten(int kind) { return kind==102 || kind==113; }
bool hnGlowing(int kind) { return hnMolten(kind) || kind==104 || kind==108 || kind==122 || kind==123; }

#if defined HN_OVERWORLD && defined HN_TERRAIN && HN_FLOOD_GI == 1
uniform sampler3D hnFloodMap;
vec3 hnVoxelAmbient(vec3 relative, vec3 normal) {
    vec3 pos=relative+fract(cameraPosition)+vec3(32,16,32)+0.58*normal;
    vec3 size=vec3(textureSize(hnFloodMap,0));
    vec3 room=min(pos,size-pos);
    float edge=smoothstep(0.5,5.0,min(room.x,min(room.y,room.z)));
    if (edge<=0.0) return vec3(0.0);
    return textureLod(hnFloodMap,pos/size,0.0).rgb*edge;
}
#endif

#ifdef HN_NETHER
// The block map reports the strongest source at a corner. A single torch
// radius makes whole lava lakes go dark a few blocks from the bank. Model
// that unresolved field with a broader core and a weak, diffuse return.
// Both terms go to zero at the same boundary as the game's light field.
vec3 hnNetherBlockLight(float level) {
    float distanceInBlocks=15.0*(1.0-clamp(level,0.0,1.0));
    float d2=distanceInBlocks*distanceInBlocks;
    vec3 nearField=vec3(1.40,0.635,0.242)/(1.0+0.117*d2);
    vec3 returnLight=vec3(0.224,0.156,0.112)/(1.0+0.023*d2);
    return (nearField+returnLight)*smoothstep(0.0,0.54,level);
}
#endif

vec3 hnShadeMaterial(vec3 base,vec3 n,vec3 p,vec2 light,float ao,int kind,vec3 sun,
                     vec3 visibility,vec4 optical,vec4 surfaceMaterial,out vec3 keyOnly) {
    keyOnly=vec3(0.0);
    vec3 v=-p*inversesqrt(max(dot(p,p),1e-6));
    float up=clamp(0.5+0.5*n.y,0.0,1.0);
    float sky=light.y*light.y;
    float open=mix(0.16,1.0,ao*ao);
    vec3 diffuse=base;
    vec3 direct=vec3(0.0);
    bool leaves=hnFoliage(kind);
    bool grass=kind==135 || kind==191 || kind==105 || kind==194 || kind==195;
    bool metal=hnMetal(kind);
    bool crystal=kind==103 || kind==106 || kind==116;
    float rough=metal ? 0.29 : (crystal ? 0.21 : (leaves ? 0.60 : 0.76));
    vec3 f0=metal ? mix(vec3(0.38),base,0.72) : vec3(crystal ? 0.019 : 0.035);
    if (optical.a>=0.0) {
        rough=optical.a;
        f0=optical.rgb;
        metal=surfaceMaterial.x>0.5;
    }
    float wet=0.0;
    #if defined HN_OVERWORLD && defined HN_TERRAIN
        if(rainStrength>0.0 && !hnGlowing(kind) && !crystal && !metal) {
            wet=hnFilm(p,light.y,rainStrength)
               * (0.19+0.81*max(n.y,0.0))*(grass ? 0.14 : (leaves ? 0.39 : 1.0));
            rough=mix(rough,0.195,wet*(1.0-0.52*surfaceMaterial.y));
            // Wet porous faces absorb more light, but carry less free film.
            diffuse*=1.0-wet*(0.19+0.29*surfaceMaterial.y);
        }
    #endif
    if(metal) diffuse*=optical.a>=0.0 ? 0.0 : 0.17;
    else diffuse*=1.0-f0;
    vec3 glint=vec3(0.0);
    #ifdef HN_NETHER
        vec3 lamp=hnNetherBlockLight(light.x);
    #else
        vec3 lamp=hnBlockLight(light.x);
    #endif
    #if defined HN_OVERWORLD && defined HN_TERRAIN && HN_LAMPLIGHT == 1
        if (light.x > 0.0) lamp = hnLocalBlockLight(p,n,light.x,lamp,v,rough,f0,frameTimeCounter,glint);
    #endif
    #if defined HN_OVERWORLD && defined HN_TERRAIN && HN_FLOOD_GI == 1
        vec3 propagated=hnVoxelAmbient(p,n);
        #if HN_LAMPLIGHT == 1
            // The voxel field contains the emitting cell itself. Suppress
            // duplicate energy in the direct beam but retain indirect fill
            // where direct visibility ends around a corner.
            lamp+=propagated*(0.23/(1.0+2.0*hnLuma(lamp)));
        #else
            lamp=mix(lamp,propagated,0.78*smoothstep(0.025,0.32,hnLuma(propagated)));
        #endif
    #endif
    vec3 fill=vec3(0.014,0.017,0.024)/HN_LIGHT_CONTRAST+
              lamp*(0.28+0.72*HN_LIGHT_CONTRAST);


    // A conductor rejects diffuse light. Retain the unresolved lamp and
    // environment reflection in caves and in dimensions without a sky trace.
    // Capture this before adding the sky which has its own reflected lobe.
    vec3 localIncident=fill;
    #ifdef HN_OVERWORLD
        vec3 l=sun.y>=0.0 ? sun : -sun;
        float nl=dot(n,l);
        float nv=clamp(dot(n,v),0.0,1.0);
        vec3 skyLight=hnSkyFill(sun,rainStrength);
        vec3 key=hnDirectLight(sun,rainStrength);
        // Separate the downward sky hemisphere from broad ground return.
        // The latter cools at night and reddens together with the incident light.
        vec3 ground=vec3(0.196,0.166,0.129)*(skyLight+key*abs(sun.y)*0.43);
        vec3 keyExposure=visibility*smoothstep(0.43,0.93,light.y);
        // When the key changes from moon to sun, its directional contribution
        // fades in with irradiance. Keep the ambient term continuous at dusk.
        float keyWeight=smoothstep(0.025,0.24,hnLuma(key));
        // Diffuse sky sees a hemisphere. Passing a narrow post across the sun
        // changes the beam alone. A broad horizon lobe keeps vertical faces
        // directional without stamping the shadow map onto ambient light.
        float horizon=4.0*up*(1.0-up);
        float towards=clamp(0.5+0.5*dot(n.xz,l.xz),0.0,1.0);
        float clear=keyWeight*(1.0-rainStrength);
        float shadeFill=mix(1.0,pow(HN_LIGHT_CONTRAST,-1.48),keyWeight);
        // Project upper and lower hemispheres onto the receiver. The
        // directional sky lobe redistributes the same energy around the
        // horizon. Its signed azimuthal mean is zero, even at the zenith.
        float skyView=up*(1.0-0.19*clear*(1.0-up));
        float lobe=1.0+0.78*clear*horizon*(towards-0.5);
        vec3 skyReturn=mix(ground,skyLight*lobe,skyView);
        // Beneath leaves, near-vertical sky is more visible than low sky.
        // The lower hemisphere already contains ground bounce, so account
        // for it once. Zero sky access leaves only artificial illumination.
        float canopy=1.0-clear*(1.0-sky)*(0.23-0.14*up);
        vec3 skyAmbient=skyReturn*(sky*shadeFill*canopy);
        fill+=skyAmbient;
        vec3 beam=key*(mix(1.0,HN_LIGHT_CONTRAST,keyWeight)*keyExposure*(1.0+0.16*clear));
        #ifdef HN_TERRAIN
            if (isEyeInWater==1 && sun.y>0.0 && p.y<0.0 && !hnGlowing(kind)) {
                float path=smoothstep(0.0,0.35,-p.y)*(1.0-smoothstep(10.0,25.0,length(p)));
                beam*=1.0+vec3(0.61,0.89,0.96)*path*hnReceiverLight(p,frameTimeCounter);
            }
        #endif
        // Rough surfaces retain the atlas detail. Rain fills their pores,
        // darkening diffuse return and sharpening the reflected sky.
        float grazing=pow(1.0-nv,5.0)*(1.0-rough);
        vec3 rim=f0+(1.0-f0)*grazing;
        vec3 reflected=reflect(-v,n);
        float hemisphere=smoothstep(-0.20,0.48,reflected.y);
        vec3 env=mix(ground,skyLight*(1.0+0.55*(1.0-max(reflected.y,0.0))),hemisphere);
        float polish=metal ? 0.91 : (crystal ? 1.0 : mix(0.14,0.44,wet));
        vec3 ambientSpec=env*rim*polish*sky;
        #if HN_MATERIAL_REFLECTIONS == 1 && defined HN_TERRAIN
            if (hnMetal(kind) || optical.a>=0.0) ambientSpec=vec3(0.0);
        #endif
        diffuse*=1.0-grazing*polish;
        vec3 spec=hnSpecular(n,v,l,rough,f0);
        if(grass) spec*=0.14;
        else if(leaves) spec*=0.34;
        // Compress only very hot subpixel highlights from the ideal point sun.
        spec=spec/(1.0+spec*0.09);
        // Remove the light reflected at the incident interface before
        // adding the specular lobe. Normal incidence was handled with f0.
        float entry=1.0-pow(1.0-clamp(nl,0.0,1.0),5.0)*(1.0-rough);
        direct=beam*(diffuse*(max(nl,0.0)*entry)+spec);
        bool bloom=hnFlower(kind) || kind==130 || kind==131;
        if(bloom) {
            // Redirect a fraction of the incident light through thin petal
            // tissue. Preserve saturated pigment in transmitted sunlight.
            float through=max(0.0,-nl);
            float forward=pow(max(dot(-v,l),0.0),3.0);
            float thin=clamp(surfaceMaterial.z,0.0,1.0);
            vec3 dye=mix(base,sqrt(max(base,vec3(0.0))),0.25);
            direct+=beam*dye*(0.072*(1.0-abs(nl))+through*thin*(0.58+0.38*forward));
        } else if(leaves) {
            float forward=pow(max(0.0,dot(-v,l)),4.0);
            vec3 leaf=sqrt(max(base,vec3(0.0)));
            float chlorophyll=smoothstep(0.0,0.055,base.g-0.5*(base.r+base.b));
            vec3 filterColor=hnCanopy(kind) ? vec3(1.00,0.93,0.61) : vec3(0.91,0.89,0.55);
            leaf*=mix(vec3(1.0),filterColor,chlorophyll);
            float through=max(-nl,0.0);
            direct+=beam*leaf*(0.065+through*(0.31+0.71*forward)
                    +0.19*forward*(1.0-nv));
        }
        if (!metal && !bloom && surfaceMaterial.z > 0.0) {
            direct+=beam*sqrt(base)*max(0.0,-nl)*surfaceMaterial.z*0.33;
        }
        // Vertex AO approximates missing diffuse directions. The shadow
        // map already measures direct visibility at the light.
        direct*=mix(0.92,1.0,open);
        keyOnly=direct*(1.0-nightVision);
        direct+=ambientSpec*open;
    #elif defined HN_END
        #if HN_ORBIT == 1
            vec3 l=hnGiantAxis(frameTimeCounter);
        #else
            vec3 l=normalize(vec3(-1,0.52,-0.25));
        #endif
        vec3 islandSky=mix(vec3(0.030,0.034,0.053),vec3(0.110,0.147,0.223),up);
        direct=vec3(0.54,0.48,0.39)*HN_LIGHT_CONTRAST*(diffuse*max(dot(n,l),0.0)+hnSpecular(n,v,l,rough,f0));
        if(!metal && surfaceMaterial.z>0.0)
            direct+=vec3(0.54,0.48,0.39)*sqrt(max(base,vec3(0.0)))*max(-dot(n,l),0.0)*surfaceMaterial.z*0.33;
        #if HN_ORBIT == 1
            hnOrbitLight(p,n,v,base,kind,frameTimeCounter,islandSky,direct);
        #endif
        fill+=islandSky;
        localIncident+=islandSky;
    #elif defined HN_NETHER
        // A cool ceiling of suspended ash and a warm lower hemisphere.
        // A slight tilt separates perpendicular walls. Keep it fixed in
        // world space so the fill stays put when the player turns.
        vec3 axis=vec3(-0.29,0.907,0.305);
        vec3 mistColor=hnLinear(fogColor);
        vec3 haze=mistColor*(0.104/(1.0+2.0*hnLuma(mistColor)));
        vec3 roof=vec3(0.136,0.189,0.269)+haze;
        vec3 bed=vec3(0.119,0.059,0.033)+haze;
        float projection=clamp(0.5+0.5*dot(n,axis),0.0,1.0);
        vec3 ambient=mix(bed,roof,projection);
        if(!metal && surfaceMaterial.z>0.0) {
            // Part of the irradiance arrives through the far face.
            ambient=mix(ambient,mix(roof,bed,projection),0.29*surfaceMaterial.z);
        }
        fill+=ambient;
        // Use the reflected hemisphere for gloss. Rough finishes average
        // the two lobes. Keep the metal response on its shared path.
        float polish=1.0-rough;
        float reflected=0.5+0.5*dot(reflect(-v,n),axis)*(1.0-rough*rough);
        vec3 env=mix(bed,roof,clamp(reflected,0.0,1.0));
        localIncident+=env;
        if(!metal && (!hnGlowing(kind) || surfaceMaterial.w>0.0)) {
            float edge=pow(1.0-clamp(dot(n,v),0.0,1.0),5.0)*polish;
            vec3 rim=mix(f0,vec3(1.0),edge);
            direct+=env*rim*(0.15+0.67*polish*polish)*open;
        }
    #endif
    if(metal) {
        float edge=pow(1.0-clamp(dot(n,v),0.0,1.0),5.0)*(1.0-rough);
        direct+=localIncident*mix(f0,vec3(1.0),edge)*open*(0.79-0.32*rough);
    }
    #if HN_DIAGNOSTIC == 6
        return keyOnly;
    #elif HN_DIAGNOSTIC == 7
        #ifdef HN_OVERWORLD
            return diffuse*skyAmbient*open;
        #else
            return vec3(0.0);
        #endif
    #elif HN_DIAGNOSTIC == 8
        return (diffuse*lamp+glint)*(0.28+0.72*HN_LIGHT_CONTRAST)*open;
    #endif
    vec3 lit=(diffuse*fill+glint*(0.28+0.72*HN_LIGHT_CONTRAST))*open+direct;
    // An authored emissive texel replaces the stock estimate.
    if(surfaceMaterial.w<=0.0 && (kind==104 || kind==108)) {
        vec3 emission=base*smoothstep(0.065,0.61,hnLuma(base))*4.2;
        lit+=emission*HN_LIGHT_CONTRAST*(kind==108 ? vec3(0.43,1.13,1.50) : vec3(1.0));
    }
    #ifdef HN_TERRAIN
        if(surfaceMaterial.w<=0.0 && (kind==122 || kind==123)) {
            // A restrained pulse on warm, bright texels preserves dark wicks.
            vec3 source=p+fract(cameraPosition)-n*0.004;
            float pulse=hnFlamePulse(floor(cameraPosition)+floor(source),frameTimeCounter,kind==122);
            float fire=smoothstep(0.24,0.86,base.r)*smoothstep(0.015,0.20,base.r-base.b);
            lit+=base*fire*pulse*(kind==122 ? 2.35 : 4.15)*HN_LIGHT_CONTRAST;
        }
    #endif
    lit+=base*surfaceMaterial.w*5.0;
    return mix(lit,max(lit,base*1.1),nightVision);
}

vec3 hnShadeMaterial(vec3 base,vec3 n,vec3 p,vec2 light,float ao,int kind,vec3 sun,
                     float visibility,vec4 optical,vec4 surfaceMaterial,out vec3 keyOnly) {
    return hnShadeMaterial(base,n,p,light,ao,kind,sun,vec3(visibility),optical,surfaceMaterial,keyOnly);
}

vec3 hnShade(vec3 base,vec3 n,vec3 p,vec2 light,float ao,int kind,vec3 sun,float visibility) {
    vec3 keyOnly;
    return hnShadeMaterial(base,n,p,light,ao,kind,sun,visibility,vec4(-1.0),vec4(0.0),keyOnly);
}
