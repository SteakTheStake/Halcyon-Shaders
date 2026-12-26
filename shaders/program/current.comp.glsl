#include "/lib/settings.glsl"
layout(local_size_x=16,local_size_y=16,local_size_z=1) in;
const ivec3 workGroups=ivec3(4,4,32);
#if HN_CURRENT >= 2
uniform usampler3D hnMap;
layout(rgba16f) writeonly uniform image3D hnStream;

// Each XZ tile reads an eight-cell apron. Six drainage steps, one velocity
// estimate and one relaxation use exactly that radius, even at tile edges.
// Recompute from the current shadow pass. No stale water survives a block edit.
shared float hnLevel[1024];
shared float hnDrain[2048];
shared vec2 hnVelocity[1024];
shared uint hnWet;
const int hnSide[4]=int[4](-1,1,-32,32);
const vec2 hnAxis[4]=vec2[4](vec2(-1,0),vec2(1,0),vec2(0,-1),vec2(0,1));

bool hnConnected(float a,float b) {
    return min(a,b)>0.0 && abs(a-b)<=24.0;
}

vec2 hnBankLimit(int i,vec2 v) {
    for(int k=0;k<4;++k) {
        if(!hnConnected(hnLevel[i],hnLevel[i+hnSide[k]]))
            v-=hnAxis[k]*max(0.0,dot(v,hnAxis[k]));
    }
    return v;
}

void main() {
    ivec2 tid=ivec2(gl_LocalInvocationID.xy);
    ivec2 base=ivec2(gl_WorkGroupID.xy)*16;
    int layer=int(gl_WorkGroupID.z);
    ivec3 cell=ivec3(base+tid,layer).xzy;
    if(gl_LocalInvocationIndex==0u) hnWet=0u;
    barrier();
    // Water heights are in 64ths. Zero means uncaptured, -1 a mapped obstacle.
    for(int q=0;q<4;++q) {
        ivec2 uv=tid+16*ivec2(q%2,q/2);
        ivec2 addr=base+uv-8;
        uint m=0u;
        if(all(greaterThanEqual(addr,ivec2(0))) && all(lessThan(addr,ivec2(64))))
            m=texelFetch(hnMap,ivec3(addr,layer).xzy,0).r;
        float h=m>=129u && m<=192u ? float(m-128u) : (m==0u ? 0.0 : -1.0);
        int i=uv.x+32*uv.y;
        hnLevel[i]=h;
        // A shallow leading edge is evidence of a drain. A short slope
        // ending at a solid wall cannot sustain a through-current.
        hnDrain[i]=h>0.0 && h<=20.0 ? 1.0 : 0.0;
        if(h>0.0) atomicOr(hnWet,1u);
    }
    barrier();
    int center=tid.x+8+32*(tid.y+8);
    if(hnWet!=0u) {
        for(int stepIndex=0;stepIndex<6;++stepIndex) {
            int src=(stepIndex%2)*1024;
            int dst=1024-src;
            for(int q=0;q<4;++q) {
                ivec2 uv=tid+16*ivec2(q%2,q/2);
                int i=uv.x+32*uv.y;
                float h=hnLevel[i];
                float outflow=hnDrain[src+i];
                if(h>0.0 && all(greaterThan(uv,ivec2(0))) && all(lessThan(uv,ivec2(31)))) {
                    for(int k=0;k<4;++k) {
                        int j=i+hnSide[k];
                        float next=hnLevel[j];
                        if(hnConnected(h,next) && next<=h+1.0)
                            outflow=max(outflow,hnDrain[src+j]-0.125);
                    }
                }
                hnDrain[dst+i]=outflow;
            }
            barrier();
        }
        for(int q=0;q<4;++q) {
            ivec2 uv=tid+16*ivec2(q%2,q/2);
            int i=uv.x+32*uv.y;
            vec2 v=vec2(0.0);
            float h=hnLevel[i];
            if(hnDrain[i]>0.0 && all(greaterThan(uv,ivec2(0))) && all(lessThan(uv,ivec2(31)))) {
                for(int k=0;k<4;++k) {
                    int j=i+hnSide[k];
                    if(!hnConnected(h,hnLevel[j]) || hnDrain[j]<=0.0) continue;
                    float drop=clamp(h-hnLevel[j],-12.0,12.0);
                    // Pressure follows the free surface. The shorter path
                    // to a draining cell diverts flow at the edge of a post.
                    v+=hnAxis[k]*(0.034*drop+0.74*(hnDrain[j]-hnDrain[i]));
                }
                v=hnBankLimit(i,v);
            }
            hnVelocity[i]=v;
        }
        barrier();
    }
    float level=hnLevel[center];
    vec3 result=vec3(0.0);
    if(level>0.0 && hnDrain[center]>0.0) {
        vec2 v=hnVelocity[center];
        vec2 sum=vec2(0.0);
        vec2 deflection=vec2(0.0);
        float weight=0.0;
        float strain=0.0;
        float pinch=0.0;
        for(int k=0;k<4;++k) {
            int j=center+hnSide[k];
            if(!hnConnected(level,hnLevel[j])) {
                if(hnLevel[j]<0.0) pinch+=abs(dot(v,hnAxis[k].yx));
                continue;
            }
            vec2 other=hnVelocity[j];
            // Split before a leading corner and close the wake behind it.
            // A straight bank or a full-width dam has no lateral opening.
            int across=k<2 ? 32 : 1;
            float along=k<2 ? v.y : v.x;
            if(hnLevel[j+across]<0.0 && hnConnected(level,hnLevel[center+across]))
                deflection-=hnAxis[k]*along;
            if(hnLevel[j-across]<0.0 && hnConnected(level,hnLevel[center-across]))
                deflection+=hnAxis[k]*along;
            strain+=length(other-v);
            sum+=other;
            weight+=1.0;
        }
        vec2 relaxed=mix(v,sum/max(weight,1.0),0.30)+0.39*deflection;
        relaxed=hnBankLimit(center,relaxed)*(1.0+min(0.23,pinch*0.24));
        result.xy=relaxed/max(1.0,length(relaxed)/1.15);
        result.z=clamp(0.63*strain+0.61*pinch,0.0,1.0);
    }
    // A falling sheet has two consecutive water faces above a neighboring
    // edge. Do not infer a fall from the second pool across an air gap.
    // The extra five bits and 1..64 height fit exactly in a half float.
    int events=0;
    if(level>=48.0) {
        if(layer>0 && texelFetch(hnMap,cell-ivec3(0,1,0),0).r==6u) events=16;
        if(layer<30) {
            for(int k=0;k<4;++k) {
                ivec3 above=cell+ivec3(ivec2(hnAxis[k]),1).xzy;
                if(any(lessThan(above.xz,ivec2(0))) || any(greaterThanEqual(above.xz,ivec2(64)))) continue;
                if(texelFetch(hnMap,above,0).r>=129u &&
                   texelFetch(hnMap,above+ivec3(0,1,0),0).r>=129u) events|=1<<k;
            }
        }
    }
    imageStore(hnStream,cell,vec4(result,level+64.0*float(events)));
}
#else
void main() {}
#endif
