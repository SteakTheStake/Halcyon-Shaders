uniform sampler2D colortex8;
uniform sampler2D colortex9;
#include "/lib/local_reflection.glsl"

vec3 hnMaterialReflection(sampler2D opaque,vec2 uv,float depth,vec4 optical) {
    vec3 view=hnViewPoint(uv,depth);
    vec3 relative=(gbufferModelViewInverse*vec4(view,1.0)).xyz;
    vec3 normal=normalize(optical.xyz);
    vec3 eye=-normalize(relative);
    float facing=clamp(dot(eye,normal),0.0,1.0);
    if (facing<=0.0) return vec3(0.0);
    vec3 reflected=reflect(-eye,normal);
    vec4 response=textureLod(colortex9,uv,0.0);
    float rough=optical.w;
    vec3 fresnel=response.rgb+(1.0-response.rgb)*pow(1.0-facing,5.0);
    vec3 sun=hnSunWorld();
    float skyAccess=response.a*response.a;
    vec3 ground=vec3(0.15,0.13,0.10)*hnSkyFill(sun,rainStrength);
    vec3 sky=mix(ground,hnAir(reflected,sun,rainStrength),smoothstep(-0.2,0.28,reflected.y));
    vec3 incident=sky*skyAccess;
    float clarity=(1.0-smoothstep(0.36,0.77,rough))*(1.0-smoothstep(26.0,54.0,-view.z));
    if (clarity>0.02) {
        vec3 origin=view+mat3(gbufferModelView)*normal*0.045;
        vec4 hit=hnTrace(opaque,origin,reflected);
        #if HN_LOCAL_REFLECTIONS == 1
            if(hit.a*clarity<0.999) {
                vec4 local=hnLocalReflection(relative+normal*0.045,reflected,rough);
                incident=mix(incident,local.rgb,local.a);
            }
        #endif
        incident=mix(incident,hit.rgb,hit.a*clarity);
    }
    return incident*fresnel*(1.0-0.53*rough);
}
