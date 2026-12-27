// Screen-space estimate of local diffuse exchange. Only visible opaque
// surfaces participate. Never sample the destination or a previous frame.
uniform sampler2D colortex5;
const vec4 colortex5ClearColor=vec4(0.0,0.0,0.0,0.0);

vec3 hnViewPoint(vec2 uv,float z) {
    vec4 h=gbufferProjectionInverse*vec4(uv*2.0-1.0,z*2.0-1.0,1.0);
    return h.xyz/max(h.w,1e-6);
}

#include "/lib/face_normal.glsl"

vec3 hnIndirect(sampler2D opaque,vec2 uv,float depth,vec3 scene,
                out float occlusion,out vec3 bounce) {
    occlusion=0.0;
    bounce=vec3(0.0);
    #if HN_INDIRECT_SAMPLES > 0
        ivec2 size=textureSize(depthtex1,0);
        ivec2 pixel=ivec2(uv*vec2(size));
        vec4 material=texelFetch(colortex5,pixel,0);
        if(material.a<0.08) return scene;
        vec3 origin=hnViewPoint(uv,depth);
        float reach=1.0-smoothstep(34.0,72.0,-origin.z);
        if(reach<0.001) return scene;
        vec3 normal=mat3(gbufferModelView)*hnBlockNormal(material.a);
        vec3 albedo=material.rgb*material.rgb;
        vec2 stepUV=1.0/vec2(size);
        float focal=0.5*float(size.y)/gbufferProjectionInverse[1][1];
        float span=clamp(focal*1.35/max(-origin.z,0.1),4.0,0.104*float(size.y));
        float blocked=0.0,contact=0.0;
        vec3 returned=vec3(0.0);
        // Fixed spiral, denser at contacts. Changing the sampling budget
        // changes resolution without temporal noise or a history buffer.
        vec2 dir=vec2(0.95394,0.3);
        for(int i=0;i<HN_INDIRECT_SAMPLES;++i) {
            float t=(float(i)+0.5)/float(HN_INDIRECT_SAMPLES);
            ivec2 at=pixel+ivec2(round(dir*(1.0+span*t*t)));
            dir=mat2(-0.737369,0.67549,-0.67549,-0.737369)*dir;
            if(any(lessThan(at,ivec2(0))) || any(greaterThanEqual(at,size))) continue;
            float z=texelFetch(depthtex1,at,0).x;
            if(z>=1.0) continue;
            vec3 delta=hnViewPoint((vec2(at)+0.5)*stepUV,z)-origin;
            float d2=dot(delta,delta);
            float inv=inversesqrt(max(d2,0.000025));
            float facing=max(0.0,(dot(delta,normal)-0.008)*inv-0.036);
            float w=facing*max(0.0,1.0-d2*0.30);
            if(w<=0.0) continue;
            blocked+=w;
            contact+=w*(1.0-smoothstep(0.0025,0.076,d2));
            vec4 neighbor=texelFetch(colortex5,at,0);
            float send=1.0;
            if(neighbor.a>0.08) {
                vec3 emitNormal=mat3(gbufferModelView)*hnBlockNormal(neighbor.a);
                send=max(0.0,-dot(delta,emitNormal)*inv);
            }
            vec3 radiance=texelFetch(opaque,at,0).rgb;
            // Nearby dyed surfaces can return a strong hue. Compress all
            // channels together and bound very saturated emissive donors.
            float peak=max(radiance.r,max(radiance.g,radiance.b));
            float flux=hnLuma(radiance);
            float color=clamp((peak-flux)/max(peak,0.001),0.0,1.0);
            float gain=1.0+0.38*color/(1.0+1.6*d2);
            returned+=radiance*(w*send*gain/(1.0+0.30*flux+0.10*peak));
        }
        float scale=reach/float(HN_INDIRECT_SAMPLES);

        // Limit loss on brightly sunlit faces, where direct light dominates.
        float ambientFraction=1.0/(1.0+2.5*hnLuma(scene));
        occlusion=min(0.48,blocked*scale*1.48)*ambientFraction;
        // Retain short-range contact at the foot of sunlit objects. Reuse
        // the same visible hemisphere, including edge and reach rejection.
        occlusion+=min(0.30,contact*scale*4.3)*(1.0-occlusion);
        #if defined HN_OVERWORLD && HN_TRACE_GI >= 1
            return scene*(1.0-occlusion);
        #else
            bounce=returned*albedo*(scale*1.34);
            return scene*(1.0-occlusion)+bounce;
        #endif
    #else
        return scene;
    #endif
}

vec3 hnIndirect(sampler2D opaque,vec2 uv,float depth,vec3 scene) {
    float occlusion;
    vec3 bounce;
    return hnIndirect(opaque,uv,depth,scene,occlusion,bounce);
}
