#include "/lib/settings.glsl"
layout(triangles) in;
// Source triangle plus seven paired root sections and two bent blades,
// or an independent three-blade tuft on a nearby turf triangle.
layout(triangle_strip,max_vertices=31) out;
in vec2 hnPatch_atlas[],hnPatch_illumination[];
in vec3 hnPatch_relativePos[],hnPatch_faceNormal[];
in vec4 hnPatch_tint[];
flat in int hnPatch_material[];
out vec2 atlas,illumination;
out vec3 relativePos,faceNormal;
out vec4 tint;
flat out int material;
#if HN_DEPTH_MODE == 2
    in vec3 hnPatch_meshOffset[],hnPatch_meshNormal[];
    out vec3 meshOffset,meshNormal;
#endif
#if HN_LABPBR == 1 || (HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0)
    flat in vec2 hnPatch_atlasMidpoint[],hnPatch_atlasHalfTile[];
    flat out vec2 atlasMidpoint,atlasHalfTile;
#endif
#if HN_VEGETATION > 0
    in vec3 hnPatch_plantLocal[];
    out vec3 plantLocal;
#endif

#if HN_DEPTH_MODE == 2 && HN_GROUND_EDGES == 1 && HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0
    #define HN_ROOT_MESH
    #define HN_GROUND_VERTEX
    uniform mat4 gbufferProjection,gbufferModelView;
    uniform vec3 cameraPosition;
    uniform float frameTimeCounter,rainStrength;
    #include "/lib/math.glsl"
    #include "/lib/ground_edges.glsl"

void hnGrow(int kind,vec3 p,vec3 normal,vec3 color,vec3 uv) {
    relativePos=p;
    faceNormal=normal;
    material=kind;
    illumination=hnPatch_illumination[0];
    tint=vec4(color,1.0);
    meshOffset=vec3(0.0);
    meshNormal=uv;
    atlas=hnPatch_atlasMidpoint[0];
    if(kind==190) {
        // Store the virtual parent bark point in meshNormal. Texture U
        // follows its original face and V unwraps down the root.
        atlas+=hnPatch_atlasHalfTile[0]*color.xy;
        tint=vec4(hnPatch_faceNormal[0].xz*0.5+0.5,color.z,1.0);
    }
    atlasHalfTile=hnPatch_atlasHalfTile[0];
    atlasMidpoint=hnPatch_atlasMidpoint[0];
    #if HN_VEGETATION > 0
        plantLocal=vec3(0.0);
    #endif
    gl_Position=gbufferProjection*(gbufferModelView*vec4(p,1.0));
    EmitVertex();
}

// Shared radial profiles meet at the same position even across two log
// faces. Narrow the ridges as they travel along the soil and bury the tips.
void hnRootSection(ivec3 cell,vec3 center,vec2 dir,vec3 lobe,float t,float fade,inout vec3 last) {
    float radius=mix(0.46,hnRootTip(lobe.y),t);
    float curve=sin(t*3.14)*(lobe.y-0.5)*0.121;
    vec2 tangent=vec2(-dir.y,dir.x);
    vec2 side=radius*dir+tangent*curve;
    ivec3 under=cell+ivec3(floor(vec3(side.x+0.5,-1.0,side.y+0.5)));
    // Stop each rail at the first missing bed. Collapse later vertices
    // onto its buried tip, even if a second patch of turf lies beyond it.
    bool freeBed=last.z>0.0 && ((under==cell-hnSoilUp) ||
        (hnRootBed(hnSoilID(under)) && hnSoilID(under+hnSoilUp)==0));
    if(freeBed) last.xy=side;
    else {
        last.z=0.0;
        side=last.xy;
    }
    float halfWidth=mix(0.31,0.070,t);
    float crossSlope=lobe.x/halfWidth;
    float crown=1.0-smoothstep(0.0,1.0,abs(crossSlope));
    float drop=(1.0-t)*(1.0-0.58*t);
    float rise=(mix(0.32,0.46,lobe.y)*crown+0.027)*drop;
    // Keep the tip buried throughout the fade. Lower the crown toward
    // grade separately so that small distant roots remain visible.
    float h=freeBed ? rise*fade-0.033+0.029*crown*drop*(1.0-fade) : -0.033;
    vec2 slope=dir*(0.25+0.67*crown)*(1.0-t)+tangent*1.35*clamp(crossSlope,-1.0,1.0);
    vec3 normal=normalize(vec3(slope.x,1.0,slope.y));
    vec2 rim=0.5*dir/max(abs(dir.x),abs(dir.y));
    float run=h-0.74*max(0.0,radius-hnRootRadius(dir,lobe,hnRootSeed(cell))+0.11);
    vec3 barkPoint=center+vec3(rim.x,run,rim.y);
    vec2 face=hnPatch_faceNormal[0].xz;
    vec2 uv=vec2(2.0*dot(rim,vec2(face.y,-face.x)),1.0-2.0*run);
    hnGrow(190,center+vec3(side.x,h,side.y),normal,vec3(uv,smoothstep(-0.02,0.15,h)),barkPoint);
}

#if HN_VEGETATION > 0
#include "/lib/wind.glsl"
#include "/lib/branch.glsl"
void hnBlades(vec3 foot,vec2 dir,vec3 turf,float seed,float fade,bool collar) {
    vec2 across=vec2(-dir.y,dir.x);
    vec2 wind=hnWind(frameTimeCounter);
    float phase=frameTimeCounter*0.001745329252;
    float breeze=sin(1381.0*phase+6.25*seed+dot(dir,vec2(2.0,1.0)));
    for(int j=0;j<(collar ? 2 : 3);++j) {
        float r=hnHash(dir*21.12+float(j)+seed);
        float s=hnHash(dir*7.83-float(j)-seed);
        float size=fade*(collar ? 0.12+0.09*seed+0.105*r : 0.078+0.103*r);
        float spread=float(j)-(collar ? 0.5 : 1.0);
        vec2 shift=across*(spread*0.014+0.019*(r-0.5));
        vec3 anchor=foot+vec3(shift.x,-0.017,shift.y);
        vec2 lean=dir*(0.24+0.57*s)+across*(0.65*spread+0.41*(r-0.5));
        lean+=wind*(0.12+0.16*breeze+0.05*sin(2167.0*phase+6.28*r))*(1.0+rainStrength);
        vec2 axis=normalize(across+dir*(2.7*r-1.35));
        vec3 w=vec3(axis.x,0.0,axis.y)*fade*(0.006+0.006*s);
        // Reverse winding when seen from behind, without rotating the plant.
        if(dot(cross(w,vec3(0,1,0)),anchor)>0.0) w=-w;
        vec3 normal=normalize(vec3(-w.z,0.009*fade,w.x));
        vec3 straw=mix(turf*vec3(0.54,0.85,0.40),turf*vec3(1.42,1.56,0.78),r);
        for(int k=0;k<3;++k) {
            float t=float(k)/3.0;
            vec3 axisPoint=anchor+size*vec3(lean.x*t*t,t*(1.29-t*(0.54-0.17*r)),lean.y*t*t);
            vec3 shade=straw*(0.25+1.40*t);
            vec3 crossbar=w*(1.0-0.97*t*t);
            hnGrow(191,axisPoint-crossbar,normal,shade*0.84,vec3(-1,t,0));
            hnGrow(191,axisPoint+crossbar,normal,shade,vec3(1,t,0));
        }
        vec3 tip=anchor+size*vec3(lean.x,0.75+0.17*r,lean.y);
        hnGrow(191,tip,normalize(normal+vec3(0.0,0.48,0.0)),straw*1.61,vec3(0,1,0));
        EndPrimitive();
    }
}

void hnTuft(ivec3 cell,vec3 center,vec2 dir,float seed,float fade) {
    float clump=hnHash(dir*14.56+seed);
    vec3 lobe=hnRootLobe(dir,seed);
    vec2 side=dir*(hnRootRadius(dir,lobe,seed)+0.023+0.135*clump);
    ivec3 under=cell+ivec3(floor(vec3(side.x+0.5,-1.0,side.y+0.5)));
    uint bits=texelFetch(hnSoilMap,under,0).r;
    if(int(bits>>24u)!=135 || hnSoilID(under+hnSoilUp)!=0) return;
    hnBlades(center+vec3(side.x,0.0,side.y),dir,hnTurfColor(bits),clump,fade,true);
}

// Locate a jittered, world-anchored patch in the owning triangle. The
// barycentric height puts the base on the actual displaced ground.
void hnMeadow() {
    if(hnPatch_meshNormal[0].y<0.99 || length(hnPatch_relativePos[0])>9.5) return;
    vec3 a=hnPatch_relativePos[0],b=hnPatch_relativePos[1],c=hnPatch_relativePos[2];
    vec3 local=(a+b+c)/3.0+fract(cameraPosition);
    ivec3 cell=ivec3(floor(local-vec3(0.0,0.28,0.0)))+hnSoilOrigin;
    if(hnSoilFade(cell,a)<=0.0 || hnSoilID(cell+hnSoilUp)!=0) return;
    uint bits=texelFetch(hnSoilMap,cell,0).r;
    if(int(bits>>24u)!=135) return;
    float seed=hnRootSeed(cell);
    vec2 zone=floor(fract(local.xz)*4.0);
    vec2 basis=zone+seed*31.021;
    float patchSeed=hnHash(basis);
    if(patchSeed<0.08) return;
    vec2 offset=vec2(hnHash(basis+3.14),hnHash(basis-7.03));
    vec2 q=(zone+0.19+0.62*offset)*0.25+floor(local.xz)-fract(cameraPosition.xz);
    mat2 triangle=mat2(b.xz-a.xz,c.xz-a.xz);
    if(abs(determinant(triangle))<0.000001) return;
    vec2 coord=inverse(triangle)*(q-a.xz);
    if(min(coord.x,coord.y)<0.0 || coord.x+coord.y>1.0) return;
    vec3 foot=a+(b-a)*coord.x+(c-a)*coord.y;
    float fade=1.0-smoothstep(4.7,9.0,length(foot));
    if(fade<=0.0) return;
    vec2 dir=vec2(cos(6.283*patchSeed),sin(6.283*patchSeed));
    hnBlades(foot,dir,hnTurfColor(bits),seed,fade,false);
}
#endif

void hnButtress() {
    if(!hnUprightBark(hnPatch_material[0]) || abs(hnPatch_faceNormal[0].y)>0.01 ||
        dot(hnPatch_meshNormal[0],hnPatch_meshNormal[0])<0.25) return;
    vec3 p[3];
    for(int i=0;i<3;++i) p[i]=hnPatch_relativePos[i]-hnPatch_meshOffset[i]+fract(cameraPosition);
    vec3 origin=floor((p[0]+p[1]+p[2])/3.0-hnPatch_faceNormal[0]*0.15);
    // Exactly one incident triangle owns each horizontal bottom interval.
    int a=-1;
    for(int j=0;j<3;++j)
        if(abs(p[j].y-origin.y)<0.001 && abs(p[(j+1)%3].y-origin.y)<0.001) a=j;
    if(a<0) return;
    int b=(a+1)%3;
    ivec3 cell=ivec3(origin)+hnSoilOrigin;
    vec3 center=origin+vec3(0.5,0.0,0.5)-fract(cameraPosition);
    float distanceToBase=length(center);
    float fade=(1.0-smoothstep(9.5,13.5,distanceToBase))*hnSoilFade(cell,center);
    if(fade<=0.0 ||
       !hnGroundedLog(cell,hnSoilID(cell-hnSoilUp))) return;
    ivec3 outside=cell+ivec3(round(hnPatch_faceNormal[0]));
    if(!hnRootBed(hnSoilID(outside-hnSoilUp)) || hnSoilID(outside)!=0) return;
    vec2 lo=p[a].xz-origin.xz-0.5,hi=p[b].xz-origin.xz-0.5;
    vec2 d0=normalize(lo),d1=normalize(hi);
    float seed=hnRootSeed(cell);
    vec3 l0=hnRootLobe(d0,seed),l1=hnRootLobe(d1,seed);
    if(max(l0.z,l1.z)>0.003) {
        vec3 rail0=vec3(0,0,1),rail1=vec3(0,0,1);
        for(int k=0;k<7;++k) {
            float t=float(k)/6.0;
            hnRootSection(cell,center,d1,l1,t,fade,rail1);
            hnRootSection(cell,center,d0,l0,t,fade,rail0);
            if(rail0.z+rail1.z==0.0) break;
        }
        EndPrimitive();
    }
    #if HN_VEGETATION > 0
        // Twenty world-stable potential tufts per face. End the fade
        // before an edge is ever subdivided fewer than twenty times.
        if(distanceToBase>=7.8) return;
        vec2 axis=abs(hnPatch_faceNormal[0].zx);
        float left=dot(min(lo,hi),axis),right=dot(max(lo,hi),axis);
        float u=(floor((left+0.5)*20.0+0.5001)+0.5)/20.0-0.5;
        if(u<right-0.00001) {
            vec2 at=0.5*hnPatch_faceNormal[0].xz+axis*u;
            vec2 dir=normalize(at+axis*(hnHash(at*10.0+seed)-0.5)*0.038);
            hnTuft(cell,center,dir,seed,1.0-smoothstep(5.0,7.8,distanceToBase));
        }
    #endif
}
#endif

void main() {
    for(int i=0;i<3;++i) {
        gl_Position=gl_in[i].gl_Position;
        atlas=hnPatch_atlas[i];
        illumination=hnPatch_illumination[i];
        relativePos=hnPatch_relativePos[i];
        faceNormal=hnPatch_faceNormal[i];
        tint=hnPatch_tint[i];
        material=hnPatch_material[i];
        #if HN_DEPTH_MODE == 2
            meshOffset=hnPatch_meshOffset[i];
            meshNormal=hnPatch_meshNormal[i];
        #endif
        #if HN_LABPBR == 1 || (HN_NATURAL_RELIEF == 1 && HN_SURFACE_DETAIL > 0 && HN_DIAGNOSTIC == 0)
            atlasMidpoint=hnPatch_atlasMidpoint[i];
            atlasHalfTile=hnPatch_atlasHalfTile[i];
        #endif
        #if HN_VEGETATION > 0
            plantLocal=hnPatch_plantLocal[i];
        #endif
        EmitVertex();
    }
    EndPrimitive();
    #ifdef HN_ROOT_MESH
        #if HN_VEGETATION > 0
            if(hnPatch_material[0]==135) { hnMeadow(); return; }
            if(hnBark(hnPatch_material[0]) && hnBranch()) return;
        #endif
        hnButtress();
    #endif
}
