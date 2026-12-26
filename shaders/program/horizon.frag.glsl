#include "/lib/settings.glsl"
#include "/lib/environment.glsl"
#include "/lib/light.glsl"
in vec3 distantPoint;
in vec3 distantNormal;
in vec4 distantColor;
in vec2 distantLight;
flat in int distantKind;
#ifdef HN_FAR_WATER
    uniform sampler2D depthtex0;
    /* RENDERTARGETS: 0 */
#else
    #ifndef RGBA16F
    const int RGBA16F=34842;
    #endif
    const int colortex3Format=RGBA16F;
    const vec4 colortex3ClearColor=vec4(0.0,0.0,0.0,0.0);
    /* RENDERTARGETS: 3 */
#endif
void main() {
    if(distantColor.a<0.01) discard;
    vec3 base=hnLinear(distantColor.rgb);
    vec3 n=dot(distantNormal,distantNormal)>0.001 ? normalize(distantNormal) : vec3(0,1,0);
    vec3 sun=hnSunWorld();
    vec3 color=hnShade(base,n,distantPoint,distantLight,1.0,distantKind,sun,1.0);
    float alpha=1.0;
    #ifdef HN_FAR_WATER
        // Vanilla glass and water draw afterwards. Do not tint a closer
        // opaque foreground pixel when the two depth ranges overlap.
        ivec2 q=ivec2(gl_FragCoord.xy);
        vec2 xy=gl_FragCoord.xy/vec2(textureSize(depthtex0,0))*2.0-1.0;
        float z=texelFetch(depthtex0,q,0).r;
        vec4 nearView=gbufferProjectionInverse*vec4(xy,z*2.0-1.0,1.0);
        if(z<1.0 && -nearView.z<-(gbufferModelView*vec4(distantPoint,1.0)).z*nearView.w) discard;
        alpha=distantColor.a;
        if(distantKind==101) {
            vec3 eye=normalize(-distantPoint);
            if(dot(n,eye)<0.0) n=-n;
            float nv=clamp(dot(n,eye),0.0,1.0);
            float fresnel=0.0204+0.9796*pow(1.0-nv,5.0);
            vec3 sky=hnSky(reflect(-eye,n),sun,rainStrength,frameTimeCounter,cameraPosition.y+distantPoint.y,true);
            vec3 ambient=hnSkyFill(sun,rainStrength)+0.53*hnDirectLight(sun,rainStrength)*max(sun.y,0.0);
            vec3 lagoon=mix(vec3(0.016,0.319,0.334),base,0.25);
            #if HN_BIOME_AIR == 1
                lagoon=hnLocalWaterColor(lagoon,hnWaterTintWeights(distantColor.rgb));
            #endif
            color=mix(lagoon*vec3(0.17,0.155,0.30)*ambient,sky,fresnel)*distantLight.y*distantLight.y;
            alpha=mix(0.72,1.0,fresnel);
        }
    #endif
    gl_FragData[0]=vec4(color,alpha);
}
