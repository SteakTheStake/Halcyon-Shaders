// The host supplies the fragment parameters, uniforms and depth conversion.
// Keep distant surfaces out of vanilla temporal, reflection and GI histories.
#include "/lib/settings.glsl"
#include "/lib/math.glsl"
#include "/lib/light.glsl"
layout(location=0) out vec4 hnFarScene;
layout(location=1) out vec4 hnFarTag;

vec3 hnFarFace(uint id) {
    const vec3 axes[3]=vec3[3](vec3(0,1,0),vec3(0,0,1),vec3(1,0,0));
    return axes[min(id/2u,2u)]*((id%2u)==0u ? -1.0 : 1.0);
}

void voxy_emitFragment(VoxyFragmentParameters sampleData) {
    vec2 uv=gl_FragCoord.xy/vec2(viewWidth,viewHeight);
    vec4 homogeneous=vxViewProjInv*vec4(2.0*vec3(uv,gl_FragCoord.z)-1.0,1.0);
    vec3 relative=homogeneous.xyz/max(homogeneous.w,1e-7);
    float distanceToEye=max(0.001,length(relative));
    vec3 ray=relative/distanceToEye;
    vec3 sun=mat3(gbufferModelViewInverse)*sunPosition;
    sun=dot(sun,sun)>0.01 ? normalize(sun) : vec3(0,1,0);
    vec3 face=hnFarFace(sampleData.face);
    vec2 levels=clamp((sampleData.lightMap*16.0-0.5)/15.0,0.0,1.0);
    int kind=int(sampleData.customId);
    vec3 base=hnLinear(sampleData.sampledColour.rgb*sampleData.tinting.rgb);
    #if HN_DIAGNOSTIC == 1
        if(!hnGlowing(kind)) base=vec3(0.58);
    #endif
    float alpha=1.0;
    vec3 color=hnShade(base,face,relative,levels,1.0,kind,sun,1.0);
    vec3 sky=hnSkyFill(sun,rainStrength);
    #ifdef HN_DISTANT_ALPHA
        alpha=sampleData.sampledColour.a;
        if(alpha<=0.004) discard;
        if(kind==101 || kind==109) {
            // At this scale wave slopes are unresolved. Integrate a broad
            // sky reflection against tinted, attenuated bottom return.
            float grazing=1.0-clamp(abs(dot(face,ray)),0.0,1.0);
            float reflectance=0.0204+0.9796*pow(grazing,5.0);
            vec3 openWater=sky*(0.72+0.72*grazing)*levels.y*levels.y;
            color=mix(color*vec3(0.17,0.47,0.58),openWater,reflectance);
            alpha=mix(0.70,1.0,reflectance);
        }
    #else
        if(hnMolten(kind)) color+=base*(kind==113 ? 0.48 : 1.9)*HN_LAVA_INTENSITY;
    #endif
    #if HN_DIAGNOSTIC >= 5 && HN_DIAGNOSTIC <= 16
        if(HN_DIAGNOSTIC==12) color=vec3(levels.x,0.0,levels.y);
        else if(HN_DIAGNOSTIC<6 || HN_DIAGNOSTIC>8) color=vec3(0.0);
    #else
        // Match the near pass's extinction at the terrain transition.
        float elevation=clamp(cameraPosition.y+relative.y*0.5-65.0,-15.0,240.0);
        float opticalDepth=distanceToEye*exp(-elevation*0.009)*mix(0.00146,0.0094,rainStrength);
        vec3 transmission=exp(-opticalDepth*mix(vec3(0.80,0.98,1.28),vec3(1),rainStrength));
        float forward=max(dot(ray,sun),0.0);
        vec3 haze=sky*mix(vec3(2.85,2.20,1.78),vec3(1.36),rainStrength);
        haze+=hnDirectLight(sun,rainStrength)*pow(forward,8.0)*0.18;
        color=mix(haze,color,transmission);
    #endif
    hnFarScene=vec4(color,alpha);
    // Separate color blending from classification on the second target.
    hnFarTag=vec4(0.0,0.0,0.0,0.065);
}
