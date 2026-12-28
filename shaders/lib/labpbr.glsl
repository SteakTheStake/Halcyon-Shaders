// Channel layout and measured conductor constants follow LabPBR 1.3.
#include "/lib/lab_flags.glsl"
uniform sampler2D normals;
uniform sampler2D specular;

vec3 hnConductorF0(int metal, vec3 base) {
    const vec3 index[8]=vec3[8](
        vec3(2.9114,2.9497,2.5845),vec3(0.18299,0.42108,1.3734),
        vec3(1.3456,0.96521,0.61722),vec3(3.1071,3.1812,2.3230),
        vec3(0.27105,0.67693,1.3164),vec3(1.9100,1.8300,1.4400),
        vec3(2.3757,2.0847,1.8453),vec3(0.15943,0.14512,0.13547));
    const vec3 extinction[8]=vec3[8](
        vec3(3.0893,2.9318,2.7670),vec3(3.4242,2.3459,1.7704),
        vec3(7.4746,6.3995,5.3031),vec3(3.3314,3.3291,3.1350),
        vec3(3.6092,2.6248,2.2921),vec3(3.5100,3.4000,3.1800),
        vec3(4.2655,3.7153,3.1365),vec3(3.9291,3.1900,2.3808));
    if (metal<230 || metal>237) return clamp(base,0.0,1.0);
    vec3 n=index[metal-230], k=extinction[metal-230];
    return ((n-1.0)*(n-1.0)+k*k)/((n+1.0)*(n+1.0)+k*k);
}

mat3 hnSurfaceFrame(vec3 geometryNormal,vec3 position,vec2 uv) {
    vec2 dx=dFdx(uv),dy=dFdy(uv);
    vec3 px=dFdx(position),py=dFdy(position);
    float det=dx.x*dy.y-dx.y*dy.x;
    // Divide out UV scale before testing for degeneracy. A valid close-up
    // with a large atlas otherwise looks like a zero-length tangent.
    vec3 tangent=(px*dy.y-py*dx.y)*sign(det)/max(abs(det),1e-22);
    tangent-=geometryNormal*dot(tangent,geometryNormal);
    if (dot(tangent,tangent)<1e-12) {
        tangent=cross(abs(geometryNormal.y)<0.9 ? vec3(0,1,0) : vec3(1,0,0),geometryNormal);
    }
    tangent=normalize(tangent);
    vec3 bitangent=cross(geometryNormal,tangent);
    if (dot(bitangent,(py*dx.x-px*dy.x)*sign(det))<0.0) bitangent=-bitangent;
    return mat3(tangent,bitangent,geometryNormal);
}

vec2 hnRelief(vec2 uv,vec2 midpoint,vec2 halfTile,vec3 eye,vec2 dx,vec2 dy) {
    // Eight coarse layer intersections and a final interpolation. Clamp all
    // reads to the sprite interior so rays cannot borrow atlas neighbours.
    vec2 radius=max(abs(dx),abs(dy));
    vec2 pad=max(0.75/vec2(textureSize(normals,0)),radius);
    if(eye.z<0.09 || any(lessThanEqual(halfTile,pad))) return uv;
    vec2 lo=midpoint-halfTile+pad,hi=midpoint+halfTile-pad;
    if(any(lessThan(uv,lo)) || any(greaterThan(uv,hi)) || dot(eye.xy,eye.xy)<1e-9) return uv;
    vec4 start=textureGrad(normals,hnStyleTexel(uv,midpoint,halfTile,vec2(textureSize(normals,0))),dx,dy);
    float initial=1.0-start.a;
    if(initial<0.002 || all(equal(start.rgb,vec3(0.0)))) return uv;
    // Fade displacement close to a sprite boundary instead of stretching
    // its outside texel across a bevel. Protect subpixel geometry too.
    vec2 distanceToEdge=(halfTile-pad-abs(uv-midpoint))/halfTile;
    float fade=smoothstep(0.0,0.22,min(distanceToEdge.x,distanceToEdge.y));
    vec2 footprint=pad/halfTile;
    fade*=1.0-smoothstep(0.24,0.85,max(footprint.x,footprint.y));
    vec2 travel=-eye.xy/max(eye.z,0.19)*halfTile*0.5*fade*smoothstep(0.09,0.24,eye.z);
    if(fade<=0.0) return uv;
    float before=initial;
    vec2 prev=uv;
    for (int layer=1;layer<=8;++layer) {
        float depth=float(layer)*0.125;
        vec2 at=clamp(uv+travel*depth,lo,hi);
        float error=1.0-textureGrad(normals,hnStyleTexel(at,midpoint,halfTile,vec2(textureSize(normals,0))),dx,dy).a-depth;
        if (error<=0.0) return mix(at,prev,clamp(-error/max(before-error,0.00001),0.0,1.0));
        prev=at;
        before=error;
    }
    return prev;
}

bool hnLabMaterial(vec2 uv, vec2 dx, vec2 dy, vec3 base, mat3 frame,
                   inout vec3 normal, inout float ao,
                   out vec4 optical, out vec4 properties) {
    vec4 map=textureGrad(normals,uv,dx,dy);
    vec4 surface=textureGrad(specular,uv,dx,dy);
    bool mapped=hnLabNormal(map);
    if(mapped) {
        vec2 xy=map.rg*2.0-1.0;
        xy*=step(vec2(0.004),abs(xy));
        float z=sqrt(max(0.002,1.0-dot(xy,xy)));
        normal=normalize(frame*vec3(xy,z));
        ao*=map.b;
    }
    int id=int(round(surface.g*255.0));
    float metal=float(id>=230);
    // hnSpecular squares perceptual roughness when forming its GGX alpha.
    float rough=max(0.065,1.0-surface.r);
    vec3 f0=metal>0.5 ? hnConductorF0(id,base) : vec3(surface.g);
    bool authored=hnLabSpec(surface);
    optical=authored ? vec4(f0,rough) : vec4(-1.0);
    int blue=int(round(surface.b*255.0));
    float porosity=blue<=64 ? float(blue)/64.0 : 0.0;
    float scatter=blue>=65 ? float(blue-65)/190.0 : 0.0;
    float emission=surface.a>=0.998 ? 0.0 : surface.a*(255.0/254.0);
    properties=vec4(metal,porosity,scatter,emission);
    return authored || mapped;
}
