// Screen-space estimate of local diffuse exchange. Only visible opaque
// surfaces participate. Never sample the destination or a previous frame.
uniform sampler2D colortex5;
const vec4 colortex5ClearColor=vec4(0.0,0.0,0.0,0.0);

vec3 hnViewPoint(vec2 uv,float z) {
    vec4 h=gbufferProjectionInverse*vec4(uv*2.0-1.0,z*2.0-1.0,1.0);
    return h.xyz/max(h.w,1e-6);
}

#include "/lib/face_normal.glsl"

// Zero is the clear value for ineligible geometry. Molten texels instead
// store a nonzero emission marker in RGB, lamps use 0.04 and Voxy uses 0.065.
bool hnDiffuseDonor(vec4 tag) {
    return tag.a>=0.08 || abs(tag.a-0.04)<0.006 ||
           (tag.a<0.01 && dot(tag.rgb,tag.rgb)>0.0);
}

// Keep low and mid radiances linear. Roll off very hot subpixel donors as
// a unit, so a saturated light cannot gain power by changing its hue.
vec3 hnDiffuseFlux(vec3 radiance) {
    vec3 rgb=max(radiance,vec3(0.0));
    float peak=max(rgb.r,max(rgb.g,rgb.b));
    return rgb/(1.0+0.22*max(0.0,peak-1.5));
}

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
        vec3 albedo=min(material.rgb*material.rgb,vec3(0.94));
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
            #if !defined HN_OVERWORLD || HN_TRACE_GI == 0
            vec4 neighbor=texelFetch(colortex5,at,0);
            if(!hnDiffuseDonor(neighbor)) continue;
            float send=1.0;
            if(neighbor.a>0.08) {
                vec3 emitNormal=mat3(gbufferModelView)*hnBlockNormal(neighbor.a);
                send=max(0.0,-dot(delta,emitNormal)*inv);
            }
            if(send<=0.0) continue;
            // A segment is straight in screen XY and hardware depth.
            // Test its interior against the nearest opaque layer to reject
            // transfer through foreground pillars and across floor lips.
            ivec2 stride=at-pixel;
            if(dot(vec2(stride),vec2(stride))>=9.0) {
                ivec2 midPixel=(pixel+at)/2;
                float midDepth=texelFetch(depthtex1,midPixel,0).r;
                if(midDepth<1.0) {
                    vec2 midUV=(vec2(midPixel)+0.5)*stepUV;
                    float tMid=dot(vec2(midPixel-pixel),vec2(stride))/dot(vec2(stride),vec2(stride));
                    float surfaceZ=hnViewPoint(midUV,midDepth).z;
                    float segmentZ=hnViewPoint(midUV,mix(depth,z,tMid)).z;
                    float bias=0.018+0.002*abs(segmentZ);
                    send*=1.0-smoothstep(bias,bias+0.085,surfaceZ-segmentZ);
                }
            }
            // Both faces must see each other. The finite patch subtends a
            // shrinking solid angle as distance grows. Unit weights and no
            // renormalization of misses bound a white receiver by the source.
            vec3 flux=hnDiffuseFlux(texelFetch(opaque,at,0).rgb);
            returned+=flux*(w*send/(1.0+1.45*d2));
            #endif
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
            bounce=returned*albedo*scale;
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
