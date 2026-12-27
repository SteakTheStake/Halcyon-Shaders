// Infer a thin hot layer near the apparent horizon. Warp only distant
// receivers and reject foreground silhouettes on both sample paths.
vec3 hnMirage(vec3 rgb,vec2 uv,float z) {
    if(hnDustAir<0.2 || isEyeInWater!=0 || z>=1.0) return rgb;
    vec3 sun=hnSunWorld();
    float heat=smoothstep(0.20,0.95,hnDustAir)*smoothstep(0.30,0.90,sun.y)
              *(1.0-rainStrength)*smoothstep(95.0,214.0,float(eyeBrightnessSmooth.y));
    if(heat<0.002) return rgb;
    vec4 v=gbufferProjectionInverse*vec4(uv*2.0-1.0,z*2.0-1.0,1.0);
    vec3 ray=normalize(mat3(gbufferModelViewInverse)*v.xyz);
    float reach=length(v.xyz)/max(1e-6,v.w);
    float band=smoothstep(-0.082,-0.017,ray.y)*(1.0-smoothstep(-0.011,0.043,ray.y));
    float mask=heat*band*smoothstep(28.0,78.0,reach);
    if(mask<0.002) return rgb;
    vec2 grain=vec2(dot(ray.xz,vec2(107.3,-83.9)),ray.y*530.0);
    float drift=hnNoise(grain-vec2(1.4,2.1)*frameTimeCounter)-0.5;
    vec3 up=mat3(gbufferModelView)*vec3(0,1,0);
    vec2 shift=up.xy/vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
    float bend=max(0.0,-ray.y);
    vec2 a=clamp(uv+shift*drift*0.004*mask,0.001,0.999);
    vec2 b=clamp(uv+shift*(bend+drift*0.0017),0.001,0.999);
    float cutoff=z-0.00018;
    vec3 ripple=textureLod(colortex0,a,0.0).rgb;
    vec3 inverted=min(textureLod(colortex0,b,0.0).rgb,vec3(2.4));
    float validA=step(cutoff,textureLod(depthtex0,a,0.0).r);
    float validB=step(cutoff,textureLod(depthtex0,b,0.0).r);
    vec3 shimmer=mix(rgb,ripple,validA*mask);
    return mix(shimmer,inverted,0.26*validB*mask*smoothstep(0.0,0.014,bend));
}
