// Original QA geometry. A block coast generated on the GPU without any game assets.
#include "/lib/settings.glsl"
#include "/lib/environment.glsl"
#include "/lib/light.glsl"
in vec2 texcoord;
layout(location=0) out vec4 colorOut;
layout(location=1) out float opaqueDepth;
layout(location=2) out vec4 receiver;

float ground(vec2 xz) {
    vec2 p=xz+0.5;
    float bank=abs(p.x+sin(p.y*0.12)*3.5)-8.0+0.17*p.y;
    float hump=13.5-length((p-vec2(-23,-36))*vec2(0.59,0.76));
    float farBank=8.5-length((p-vec2(25,-54))*vec2(0.44,0.87));
    float island=7.7-length((p-vec2(-6,-72))*vec2(0.48,0.73));
    float coast=max(max(island,hump),max(bank,farBank));
    float hill=hnNoise(p*0.053+8.3)+0.21*hnNoise(p*0.23);
    float seabed=62.1+clamp(coast*0.25,-5.0,0.0)+1.5*(hill-0.4);
    return floor(seabed+max(0.0,coast)*(0.48+0.98*hill));
}

int voxel(vec3 cell) {
    if(cell.y>93.0) return 0;
    float y=ground(cell.xz);
    if(cell.y<=y){
        if(y<=63.0) return 1;
        if(cell.y==y) return 2;
        return (cell.y>y-3.0) ? 3 : 4;
    }
    vec2 key=floor(cell.xz/7.0);
    float seed=hnHash(key);
    if(seed<0.23) return 0;
    vec2 root=key*7.0+vec2(3.0);
    float foot=ground(root);
    if(foot<64.0) return 0;
    vec2 d=abs(cell.xz-root);
    float peak=foot+floor(6.0+7.0*seed);
    float h=peak-cell.y;
    if(h<0.0) return 0;
    if(h>0.0 && max(d.x,d.y)==0.0) return 5;
    float width=floor(0.73+h*0.31+mod(h,2.0)*0.64);
    if(h<=(peak-foot)*0.70 && max(d.x,d.y)<=width && d.x+d.y<=width*1.6) return 6;
    return 0;
}

int march(vec3 origin,vec3 ray,int steps,out vec3 pos,out vec3 normal) {
    vec3 cell=floor(origin);
    vec3 side=sign(ray);
    vec3 stride=1.0/max(abs(ray),vec3(1e-6));
    vec3 edge=(side*(cell+0.5-origin)+0.5)*stride;
    for(int i=0;i<steps;++i) {
        vec3 axis=step(edge,edge.yzx)*step(edge,edge.zxy);
        float hit=min(edge.x,min(edge.y,edge.z));
        normal=-side*axis;
        cell-=normal;
        edge+=axis*stride;
        if(cell.y>93.0 || hit>120.0) break;
        int kind=voxel(cell);
        if(kind!=0) {
            pos=origin+hit*ray;
            return kind;
        }
    }
    return 0;
}

void main() {
    vec3 sun=hnSunWorld();
    vec3 ray=normalize((gbufferProjectionInverse*vec4(texcoord*2.0-1.0,1,1)).xyz);
    vec3 p,n;
    int kind=march(cameraPosition,ray,178,p,n);
    colorOut=vec4(0,0,0,1);
    opaqueDepth=1.0;
    receiver=vec4(0.0);
    if(kind==0) return;
    vec3 q=p-cameraPosition;
    vec2 st=abs(n.y)>0.5?p.xz:(abs(n.z)>0.5?p.xy:p.zy);
    float pixel=hnHash(floor(st*16.0));
    float coarse=hnNoise(floor(st*8.0)*0.42);
    vec3 base=vec3(0.92,0.84,0.64);
    if(kind==2) base=vec3(0.50,0.72,0.29);
    if(kind==3) base=vec3(0.47,0.32,0.21);
    if(kind==4) base=vec3(0.49,0.46,0.43);
    if(kind==5) base=vec3(0.31,0.20,0.12);
    if(kind==6) base=mix(vec3(0.11,0.27,0.19),vec3(0.48,0.68,0.26),coarse);
    base*=0.72+0.23*coarse+0.31*pixel;
    vec3 unused1,unused2;
    float lit=march(p+n*0.003,sun,64,unused1,unused2)==0?1.0:0.0;
    float axis=abs(n.x)>0.5 ? (n.x>0.0?1.0:2.0)
              : abs(n.y)>0.5 ? (n.y>0.0?3.0:4.0) : (n.z>0.0?5.0:6.0);
    receiver=vec4(sqrt(hnLinear(base)),axis/6.0);
    lit*=hnCloudVisibility(q,sun,rainStrength,frameTimeCounter);
    colorOut.rgb=hnShade(hnLinear(base),n,q,vec2(0,1),0.94,kind==6?105:0,sun,lit);
    opaqueDepth=(10.0+1.0/q.z)/(10.0-1.0/far);
}
