uniform int heldItemId;
uniform int heldItemId2;
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;

// Test each sample independently against opaque depth. Repeatedly
// averaging visibility during the march would over-darken partial cover.
float hnHandRay(vec3 origin,vec3 light,vec2 focal,ivec2 size) {
    float visible=1.0;
    for(int i=1;i<=8;i++) {
        vec3 q=mix(origin,light,float(i)/9.0);
        vec2 uv=0.5-focal*q.xy/min(q.z,-0.01);
        if(any(greaterThan(abs(uv-0.5),vec2(0.497)))) break;
        float z=texelFetch(depthtex1,ivec2(uv*vec2(size)),0).r;
        float gap=hnViewPoint(uv,z).z-q.z;
        visible*=1.0-smoothstep(0.028,0.18,gap)*(1.0-smoothstep(3.0,6.0,gap));
        if(visible<=0.0) break;
    }
    return visible;
}

float hnHandVisibility(vec3 origin,vec3 light) {
    vec2 focal=0.5/vec2(gbufferProjectionInverse[0][0],gbufferProjectionInverse[1][1]);
    ivec2 size=textureSize(depthtex1,0);
    #if HN_SHADOW_SAMPLES >= 9
        // A fixed disk in hand space keeps the shadow stable during motion.
        // The rays separate gradually between surface contact and the lamp.
        float radius=mix(0.012,0.065,smoothstep(0.6,6.0,length(light-origin)));
        vec3 a=radius*vec3(0.85,0.35,0.0);
        vec3 b=radius*vec3(-0.35,0.85,0.0);
        return 0.25*(hnHandRay(origin,light+a,focal,size)+hnHandRay(origin,light-a,focal,size)
                    +hnHandRay(origin,light+b,focal,size)+hnHandRay(origin,light-b,focal,size));
    #else
        return hnHandRay(origin,light,focal,size);
    #endif
}

vec3 hnOneHand(vec3 view,vec3 face,int item,int level,float side) {
    if(level<=0) return vec3(0.0);
    vec3 light=vec3(side*0.36,-0.27,-0.52);
    vec3 delta=light-view;
    float d2=dot(delta,delta);
    float power=clamp(float(level)/15.0,0.0,1.0);
    float reach=power*13.0;
    float window=max(0.0,1.0-d2/max(0.01,reach*reach));
    float cosine=dot(face,delta)*inversesqrt(max(0.001,d2));
    if(window<=0.0 || cosine<=0.0) return vec3(0.0);
    vec3 tint=item==201 ? vec3(0.18,0.77,1.0) : item==202 ? vec3(0.85,0.98,1.0)
             : item==203 ? vec3(1.0,0.105,0.019) : vec3(1.0,0.473,0.142);
    float wave=item==204 ? 1.0+0.038*sin(frameTimeCounter*6.2831853+side) : 1.0;
    float visibility=hnHandVisibility(view+face*0.034,light);
    return tint*(5.8*power*power*window*window*wave*cosine*visibility/(1.1+d2));
}
vec3 hnHandLight(vec2 uv,float z) {
    if(max(heldBlockLightValue,heldBlockLightValue2)<=0) return vec3(0.0);
    vec3 p=hnViewPoint(uv,z);
    if(-p.z<0.53 || -p.z>14.0) return vec3(0.0);
    vec4 receiver=textureLod(colortex5,uv,0.0);
    if(receiver.a<0.08) return vec3(0.0);
    vec3 n=mat3(gbufferModelView)*hnBlockNormal(receiver.a);
    vec3 light=hnOneHand(p,n,heldItemId,heldBlockLightValue,1.0)
              +hnOneHand(p,n,heldItemId2,heldBlockLightValue2,-1.0);
    return light*receiver.rgb*receiver.rgb;
}
