#include "/lib/settings.glsl"
#include "/lib/environment.glsl"
in vec2 texcoord;
uniform sampler2D colortex0;
uniform sampler2D depthtex1;
#if defined HN_OVERWORLD && defined DISTANT_HORIZONS
    #include "/lib/horizon_depth.glsl"
    uniform sampler2D dhDepthTex0;
    uniform sampler2D colortex3;
#endif
#include "/lib/indirect.glsl"
#if defined HN_NETHER && HN_NETHER_LIGHT > 0
    #include "/lib/nether_light.glsl"
#endif
#if HN_CAVERNS == 1 && HN_DIAGNOSTIC == 0
    #include "/lib/lamps_in_hand.glsl"
#endif
#ifdef HN_OVERWORLD
    #if HN_CONTACT_SHADOWS == 1
        uniform sampler2D colortex6;
        uniform sampler2D colortex7;
        float hnResolveContact(vec2 uv,float z) {
            vec2 size=vec2(textureSize(colortex7,0));
            vec2 pixel=uv*size-0.5;
            vec2 base=floor(pixel);
            vec2 sub=fract(pixel);
            vec3 point=hnViewPoint(uv,z);
            float viewDepth=-point.z;
            vec2 renderSize=vec2(textureSize(depthtex1,0));
            vec3 normal=mat3(gbufferModelView)*hnBlockNormal(textureLod(colortex5,uv,0.0).a);
            float shadow=0.0, total=0.0;
            for (int j=0;j<2;++j) for(int i=0;i<2;++i) {
                ivec2 at=ivec2(clamp(base+vec2(i,j),vec2(0),size-1.0));
                vec2 entry=texelFetch(colortex7,at,0).rg;
                // A sloped receiver changes view depth rapidly. Use the
                // distance to its local plane for edge-aware reconstruction.
                vec2 donorUV=(floor((vec2(at)+0.5)*renderSize/size)+0.5)/renderSize;
                vec3 donor=vec3((donorUV*2.0-1.0)*
                    vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]),-1.0)*entry.y;
                float error=abs(dot(donor-point,normal));
                float weight=(i==0 ? 1.0-sub.x : sub.x)*(j==0 ? 1.0-sub.y : sub.y);
                weight*=1.0-smoothstep(0.015,0.05+0.002*viewDepth,error);
                weight*=1.0-smoothstep(0.15,0.45+0.025*viewDepth,abs(entry.y-viewDepth));
                shadow+=weight*entry.x;
                total+=weight;
            }
            return shadow/max(total,0.25);
        }
    #endif
    #include "/lib/reflection.glsl"
    #if HN_TRACE_GI == 1
        #include "/lib/transport.glsl"
    #elif HN_TRACE_GI >= 2
        #include "/lib/variance.glsl"
    #endif
    #include "/lib/rain.glsl"
    #if HN_MATERIAL_REFLECTIONS == 1
        #include "/lib/material_reflection.glsl"
    #endif
#endif

#ifndef RGBA16F
const int RGBA16F = 34842;
#endif
const int colortex0Format = RGBA16F;
const int colortex4Format = RGBA16F;
const bool colortex4Clear = false;

/* RENDERTARGETS: 0,4 */
void main() {
    vec3 scene=textureLod(colortex0,texcoord,0.0).rgb;
    float z=textureLod(depthtex1,texcoord,0.0).r;
    #if defined HN_OVERWORLD && defined DISTANT_HORIZONS
        vec3 farPoint;
        vec4 distant=texelFetch(colortex3,ivec2(gl_FragCoord.xy),0);
        if(distant.a>0.5 && hnDistantNearer(texcoord,z,textureLod(dhDepthTex0,texcoord,0.0).r,farPoint)) {
            scene=distant.rgb;
        } else
    #elif defined HN_OVERWORLD && defined VOXY && VOXY == 3
        if(z>=1.0 && abs(texelFetch(colortex5,ivec2(gl_FragCoord.xy),0).a-0.065)<0.003) {
            scene*=1.0-blindness;
        } else
    #endif
    if (z>=1.0) {
        // Camera diagnostics need the same HDR input as the beauty pass.
        #if HN_DIAGNOSTIC >= 5 && HN_DIAGNOSTIC <= 16
            scene=vec3(0.0);
        #else
        vec3 sun=hnSunWorld();
        vec4 p=gbufferProjectionInverse*vec4(texcoord*2.0-1.0,1.0,1.0);
        vec3 ray=normalize(mat3(gbufferModelViewInverse)*p.xyz);
        #if defined HN_OVERWORLD
            scene=hnSky(ray,sun,rainStrength,frameTimeCounter,cameraPosition,false);
        #elif defined HN_END
            scene=hnVoid(ray,frameTimeCounter,2.0*gbufferProjectionInverse[1][1]/viewHeight);
        #else
            scene=hnHorizon(ray,sun);
        #endif
        scene*=1.0-blindness;
        #endif
    } else {
        #if HN_DIAGNOSTIC >= 13 && HN_DIAGNOSTIC <= 16
            #if defined HN_OVERWORLD && HN_TRACE_GI >= 2
                scene=hnPathDebug(texcoord);
            #else
                scene=vec3(0);
            #endif
        #elif HN_DIAGNOSTIC < 5 || HN_DIAGNOSTIC > 16 || (HN_DIAGNOSTIC >= 9 && HN_DIAGNOSTIC <= 11)
        float occlusion;
        vec3 bounce;
        scene=hnIndirect(colortex0,texcoord,z,scene,occlusion,bounce);
        #if defined HN_NETHER && HN_NETHER_LIGHT > 0 && (HN_DIAGNOSTIC == 0 || HN_DIAGNOSTIC == 10)
            vec3 ambient=hnNetherDiffuse(texcoord,z,occlusion);
            bounce+=ambient;
            scene+=ambient;
        #endif
        #if HN_CAVERNS == 1 && HN_DIAGNOSTIC == 0
            scene+=hnHandLight(texcoord,z)*(1.0-occlusion);
        #endif
        #if defined HN_OVERWORLD && HN_TRACE_GI == 1
            bounce=hnTransport(colortex0,texcoord,z);
            scene+=bounce;
        #elif defined HN_OVERWORLD && HN_TRACE_GI >= 2
            bounce=hnFilteredPaths(texcoord,z);
            scene+=bounce;
        #endif
        float contact=0.0;
        #if defined HN_OVERWORLD && HN_CONTACT_SHADOWS == 1
            contact=hnResolveContact(texcoord,z);
            // Undo diffuse occlusion on the separated beam. Contact should
            // never subtract more than that beam and consume ambient or GI.
            vec3 key=textureLod(colortex6,texcoord,0.0).rgb;
            scene=max(vec3(0.0),scene+key*(occlusion-0.72*contact));
        #endif
        #if HN_DIAGNOSTIC == 9
            scene=vec3(occlusion);
        #elif HN_DIAGNOSTIC == 10
            scene=bounce;
        #elif HN_DIAGNOSTIC == 11
            scene=vec3(contact);
        #elif defined HN_OVERWORLD
            bool materialReflection=false;
            #if HN_MATERIAL_REFLECTIONS == 1
                vec4 optical=textureLod(colortex8,texcoord,0.0);
                materialReflection=optical.w>0.0;
                if (materialReflection) scene+=hnMaterialReflection(colortex0,texcoord,z,optical);
            #endif
            if(!materialReflection && rainStrength>0.0 && isEyeInWater==0) {
                scene=hnWetReflection(colortex0,scene,texcoord,z);
            }
        #endif
        #endif
    }
    #if defined HN_NETHER && HN_NETHER_LIGHT == 2 && HN_DIAGNOSTIC == 0
        scene+=hnNetherHaze(texcoord,z);
    #endif
    gl_FragData[0]=vec4(scene,1.0);
    gl_FragData[1]=vec4(scene,1.0);
}
