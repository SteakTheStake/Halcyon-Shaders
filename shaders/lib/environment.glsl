uniform vec3 cameraPosition;
uniform vec3 sunPosition;
uniform vec3 fogColor;
uniform float rainStrength;
uniform float frameTimeCounter;
uniform float viewWidth, viewHeight;
uniform float far;
#if defined HN_OVERWORLD && defined DISTANT_HORIZONS
    uniform int dhRenderDistance;
#endif
uniform float blindness;
uniform float nightVision;
uniform ivec2 eyeBrightnessSmooth;
uniform int isEyeInWater;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferModelView;
uniform mat4 gbufferProjectionInverse;
#include "/lib/math.glsl"

vec3 hnSunWorld() {
    vec3 v=mat3(gbufferModelViewInverse)*sunPosition;
    return dot(v,v)>0.01 ? normalize(v) : vec3(0.0,1.0,0.0);
}

#if defined HN_OVERWORLD
    #include "/lib/sky.glsl"
    #ifdef HN_LENS
        #include "/lib/shadow.glsl"
    #endif
    #include "/lib/shafts.glsl"
#elif defined HN_END && defined HN_RESOLVE
    #include "/lib/void.glsl"
#endif

vec3 hnHorizon(vec3 ray,vec3 sun) {
    #ifdef HN_OVERWORLD
        return hnAir(ray,sun,rainStrength);
    #elif defined HN_END
        return vec3(0.0038,0.0056,0.011);
    #else
        return hnLinear(fogColor)*0.48+vec3(0.028,0.013,0.009);
    #endif
}

float hnHeightColumn(float eyeHeight,float hitHeight,float base,float scaleHeight) {
    float a=clamp((eyeHeight-base)/scaleHeight,-0.24,9.0);
    float b=clamp((hitHeight-base)/scaleHeight,-0.24,9.0);
    float delta=b-a;
    if (abs(delta)<0.002) return exp(-0.5*(a+b));
    return (exp(-a)-exp(-b))/delta;
}

vec3 hnAtmosphere(vec3 color,vec3 p,vec3 sun) {
    float dist=max(length(p),0.0001);
    vec3 ray=p/dist;
    vec3 horizon=hnHorizon(ray,sun);
    float limit=max(far,1.0);
    #if defined HN_OVERWORLD && defined DISTANT_HORIZONS
        limit=max(limit,float(dhRenderDistance));
    #elif defined HN_OVERWORLD && defined VOXY && VOXY == 3
        limit=1e7;
    #endif
    float edge=smoothstep(0.68,0.985,length(p.xz)/limit);
    float density;
    if (isEyeInWater==1) {
        // A submerged camera may be deep or inside a flooded cave. Keep
        // sky scatter tied to the local light level even at the far plane.
        float access=smoothstep(0.0,205.0,float(eyeBrightnessSmooth.y));
        float waterLight=mix(0.022,0.1+0.9*hnDay(sun),access);
        horizon=vec3(0.009,0.145,0.193)*waterLight;
        color*=exp(-vec3(0.081,0.027,0.016)*dist);
        density=0.063;
    } else if (isEyeInWater>1) {
        horizon=hnLinear(fogColor);
        density=1.3;
    } else {
        #ifdef HN_OVERWORLD
            // Keep the first few metres clear. A dark cave should not fill
            // with daylight just because the camera can see a long tunnel.
            float openAir=smoothstep(3.0,175.0,float(eyeBrightnessSmooth.y));
            // Integrate exponential height fog along the segment, limiting
            // the effective layer to keep near-vertical rays well behaved.
            float a=clamp(cameraPosition.y-65.0,-15.0,240.0)*0.009;
            float b=clamp(cameraPosition.y+p.y-65.0,-15.0,240.0)*0.009;
            float h=b-a;
            float column=abs(h)<0.002 ? exp(-0.5*(a+b)) : (exp(-a)-exp(-b))/h;
            density=mix(0.00146,0.0094,rainStrength)*column;
            #if HN_BIOME_AIR == 1
                density*=1.0-0.40*hnReefAir*openAir*(1.0-rainStrength)*min(1.0,HN_AERIAL_DEPTH);
            #endif
            density*=mix(0.105,1.0,openAir)*smoothstep(0.0,18.0,dist);
            float access=hnBeamAccess(p);
            // Scale the direct in-scattering only. Fade the shadow on
            // indirect haze with the shaft strength, keeping fog density,
            // lamp glow and the sky at the render boundary unchanged.
            float beamAccess=access;
            #if defined HN_LENS && HN_AIR_SAMPLES > 0
                beamAccess*=HN_SHAFT_STRENGTH;
                if(HN_SHAFT_STRENGTH<1.0) access=mix(1.0,access,HN_SHAFT_STRENGTH);
            #endif
            float clear=1.0-rainStrength;
            float beam=beamAccess*openAir*clear;
            float align=dot(ray,sun.y<0.0 ? -sun : sun);
            float phase=hnPhase(align,0.67);
            // Use local in-scattering for the near field and approach the
            // analytic sky asymptotically, including at the render boundary.
            vec3 haze=horizon*mix(0.63,0.34,clear)*(0.67+0.33*access);
            haze+=hnDirectLight(sun,rainStrength)*(0.092*phase+0.044)*beam;
            horizon=mix(haze,horizon,max(edge,smoothstep(65.0,220.0,dist)));
            horizon=mix(vec3(0.0015,0.0023,0.0041),horizon,openAir);
            vec3 extinction=mix(vec3(0.80,0.98,1.28),vec3(1.0),rainStrength);
            vec3 opticalDepth=dist*density*extinction;
            if (HN_AERIAL_DEPTH>0.0 && openAir>0.01) {
                // RGB approximation of wavelength-dependent molecular scatter.
                // A separate short scale height carries wet aerosols.
                float columnR=hnHeightColumn(cameraPosition.y,cameraPosition.y+p.y,64.0,165.0);
                float columnM=hnHeightColumn(cameraPosition.y,cameraPosition.y+p.y,71.0,12.0);
                float nearFade=smoothstep(3.0,21.0,dist)*openAir;
                float lowSun=1.0-smoothstep(0.12,0.53,abs(sun.y));
                float fogDay=mix(0.32,1.0,hnDay(sun));
                vec3 world=cameraPosition+p*0.48;
                float humidity=mix(0.57,1.43,hnNoise(hnBankOrigin(world.xz,frameTimeCounter)*3.0));
                vec3 molecular=hnMolecularDepth*(columnR*0.00385);
                vec3 absorb=hnAbsorption*(columnR*0.00385);
                float aerosol=columnM*humidity*(0.0012+0.0027*lowSun+0.0031*rainStrength)*fogDay;
                #if HN_BIOME_AIR == 1
                    aerosol*=1.0-0.62*hnReefAir*(1.0-rainStrength);
                #endif
                vec3 scatter=molecular+aerosol*hnAerosolTint;
                vec3 extra=(scatter+absorb)*dist*nearFade*HN_AERIAL_DEPTH;
                float rayleigh=0.75*(1.0+align*align);
                float forward=hnPhase(align,0.76);
                vec3 mist=hnSkyFill(sun,rainStrength)*(0.79+0.15*rayleigh)*fogDay;
                mist+=hnDirectLight(sun,rainStrength)*beamAccess*(0.059+0.032*forward);
                mist*=scatter/(scatter+absorb);
                float contribution=hnLuma(extra)/max(0.0001,hnLuma(opticalDepth+extra));
                horizon=mix(horizon,mist,contribution*(1.0-edge));
                opticalDepth+=extra;
            }
            vec3 transmit=(1.0-edge)*exp(-opticalDepth);
            vec3 airColor=mix(horizon,color,transmit);
            #if HN_CAVERNS == 1 && HN_DIAGNOSTIC == 0
                // Cool mineral haze changes slowly with the height of the
                // segment. Extinguish it in open air and near the eye.
                float deep=1.0-smoothstep(-38.0,48.0,cameraPosition.y+p.y*0.42);
                float cave=(1.0-openAir)*smoothstep(2.0,23.0,dist);
                vec3 mineral=mix(vec3(0.014,0.015,0.017),vec3(0.004,0.014,0.024),deep);
                airColor=mix(airColor,mineral,cave*(1.0-exp(-dist*(0.00060+0.0042*deep))));
            #endif
            float span=mix(dist,230.0,edge);
            airColor=hnCurtain(airColor,ray,span,sun,rainStrength*openAir,frameTimeCounter,cameraPosition,false);
            float bank=0.0;
            #if HN_BIOME_AIR == 1
                // At the terrain limit use exactly the path taken by empty sky.
                if(openAir>0.0) {
                    bank=hnBankDepth(ray,span,cameraPosition,frameTimeCounter,rainStrength,sun)*openAir;
                    if(bank>0.0) {
                        vec3 scatter=hnBankLight(ray,sun,rainStrength,mix(access,1.0,edge));
                        airColor=mix(scatter,airColor,exp(-bank));
                    }
                }
            #endif
            #if HN_DIAGNOSTIC == 20
                // Only the participating air. Exclude render-distance fade and rain curtains.
                return 1.0-exp(-opticalDepth-bank);
            #endif
            #if defined HN_LENS && HN_FLOOD_GI == 1 && HN_AIR_SAMPLES > 0
                airColor+=hnLampMist(ray,dist,rainStrength*openAir);
            #endif
            return airColor*(1.0-blindness*smoothstep(1.5,6.0,dist));
        #elif defined HN_END
            density=0.005;
        #else
            density=0.018;
        #endif
    }
    float transmit=(1.0-edge)*exp(-dist*density);
    return mix(horizon,color,transmit)*(1.0-blindness*smoothstep(1.5,6.0,dist));
}
