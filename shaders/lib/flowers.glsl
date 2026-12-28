// An analytic flower consists of a pollen dome and two whorls of curved
// petals. Both crossed cards trace the same world-space blossom. The ray
// hits are sorted along the view or light direction, inside the card mask.
// No global depth override. Stems and unmodified distant flowers use the atlas.
bool hnFlowerSurface=false;
// Separate the thicker pollen disc and calyx from a petal's thin lip.
float hnPetalTransmission=0.14;

// Intersect a unit sphere after scaling into the petal's local frame.
// Pick the surface closest to the eye, even when it lies behind the card.
bool hnFloretHit(vec3 p,vec3 ray,vec3 axes,inout float best,out vec3 hit) {
    vec3 o=p/axes,d=ray/axes;
    float a=dot(d,d),b=dot(o,d);
    float k=b*b-a*(dot(o,o)-1.0);
    if(k<=0.0) return false;
    float t=(sqrt(k)-b)/a;
    if(t<=best) return false;
    best=t;
    hit=o+t*d;
    return true;
}

#include "/lib/bloom_clusters.glsl"

vec4 hnFlowerHead(int id,vec2 uv,vec2 mid,vec2 halfTile,vec3 relative,vec3 eye,
                  vec4 sprite,inout vec3 n) {
    vec2 size=vec2(textureSize(gtexture,0));
    if(any(greaterThan(abs(halfTile*size-8.0),vec2(0.22)))) return sprite;
    ivec2 lo=ivec2(round((mid-halfTile)*size));
    if(any(lessThan(lo,ivec2(0))) || any(greaterThan(lo+16,ivec2(size)))) return sprite;

    // Recover the two deformed world axes from the atlas. Take derivatives
    // before any per-pixel culling, including the transparent texels.
    vec2 st=0.5+0.5*(uv-mid)/halfTile;
    vec2 sx=dFdx(st),sy=dFdy(st);
    vec3 dx=dFdx(relative),dy=dFdy(relative);
    float det=sx.x*sy.y-sy.x*sx.y;
    if(abs(det)<1.e-12 || dot(relative,relative)>196.0) return sprite;
    vec3 u=(dx*sy.y-dy*sx.y)/det;
    vec3 v=(dy*sx.x-dx*sy.x)/det;
    vec3 anchor=relative+(0.5-st.x)*u+(1.0-st.y)*v;
    float distanceToRoot=length(anchor);
    if(distanceToRoot>=12.0) return sprite;
    vec2 cell=mod(floor(anchor.xz+cameraPosition.xz),1024.0);
    float seed=fract(dot(cell,vec2(0.381966,0.718281))+0.143*float(id));
    // Switch the whole plant at one distance. Per-fragment dither on
    // intersecting cards produced detached specks and two silhouettes.
    if(distanceToRoot>10.8+1.2*seed) return sprite;
    float fine=1.0-smoothstep(2.8,7.5,distanceToRoot);
    if(id>=180) return hnClusterHead(id,st,u,v,eye,seed,fine,sprite,n);
    // Resolve the join with the original stem, and take the brightest
    // available petal pigment from this sprite only. If an authored shape
    // lacks a single colored crown, leave its own silhouette alone.
    int bottom=-1;
    vec3 pigment=vec3(0);
    float score=0.0;
    for(int j=0;j<13;j++) {
        vec4 c=texelFetch(gtexture,lo+ivec2(7,j),0);
        if(c.a<0.995 || c.g>max(c.r,c.b)*1.04) continue;
        bottom=j;
        float value=max(c.r,c.b)+0.28*min(c.r,c.b);
        if(value>score) { pigment=c.rgb; score=value; }
    }
    if(bottom<1 || score<0.2) return sprite;
    if(id==173 || id==179) {
        // A yellow disc can cover the center column of a white daisy.
        for(int j=1;j<=4;j++) {
            vec4 outer=texelFetch(gtexture,lo+ivec2(5,max(0,bottom-j)),0);
            if(outer.a>0.995 && min(outer.r,outer.b)>min(pigment.r,pigment.b))
                pigment=outer.rgb;
        }
    }
    bool poppy=id==170,dandelion=id==171,corn=id==172,daisy=id==173;
    bool tulip=id>=174 && id<=177,globe=id==178,bluet=id==179;
    float radius=globe ? 0.151 : (tulip ? 0.146 : (daisy ? 0.226 : (bluet ? 0.144 : 0.19)));
    float neck=(float(bottom)+0.85)/16.0;
    vec3 offset=(st.x-0.5)*u+(st.y-neck)*v;
    vec3 p=offset/radius;
    // One projected stem and leaf rosette for both crossed planes. Use
    // the source pigment and keep plants without basal foliage bare.
    vec3 crown=(neck-1.0)*v;
    vec3 growth=-normalize(v);
    HnCluster stalk=HnCluster(offset+crown,eye,fine,-99.0,vec3(0),growth);
    float rot=6.2831853*seed;
    vec4 a=texelFetch(gtexture,lo+ivec2(7,min(bottom+2,15)),0);
    vec4 b=texelFetch(gtexture,lo+ivec2(8,min(bottom+2,15)),0);
    vec4 leaf=(a.g-max(a.r,a.b))*a.a>(b.g-max(b.r,b.b))*b.a ? a : b;
    vec3 green=leaf.a>0.99 && leaf.g>max(leaf.r,leaf.b) ? leaf.rgb : vec3(0.32,0.55,0.18);
    hnPedicel(stalk,vec3(0),crown,mix(0.021,0.0135,fine),green);
    vec3 across=cross(eye,growth);
    float span=dot(across,stalk.p);
    if(!globe && span*span<0.115*dot(across,across)) {
        bool leaves=false;
        for(int row=10;row<16;row++) {
            int column=(row%2==0) ? 6 : 9;
            vec4 blade=texelFetch(gtexture,lo+ivec2(column,row),0);
            if(blade.a>0.99 && blade.g>max(blade.r,blade.b)) leaves=true;
        }
        if(leaves) {
            vec3 x=normalize(cross(growth,vec3(sin(rot),0,cos(rot))));
            vec3 z=cross(x,growth);
            for(int i=0;i<5;i++) {
                float index=float(i), turn=2.4*index;
                vec3 radial=x*cos(turn)+z*sin(turn);
                float start=tulip || dandelion ? 0.04 : 0.09+0.081*index;
                float rise=tulip ? 0.44-0.042*index : (dandelion ? 0.08+0.013*index : 0.105+0.014*index);
                float reach=(tulip ? 0.19 : (dandelion ? 0.28 : 0.21))-0.015*index;
                vec3 root=crown*start;
                vec3 tip=root+growth*min(rise,(1.0-start)*length(crown)*0.85)+radial*reach;
                float leafWidth=(tulip ? 0.055 : (corn ? 0.028 : 0.039))*(1.0-0.06*index);
                hnLamina(stalk,root,tip,cross(radial,growth),leafWidth,0.011,green*0.68,green*1.16);
            }
        }
    }
    vec4 stem=vec4(0.0);
    if(stalk.depth> -90.0) {
        n=stalk.normal;
        stem=vec4(stalk.color,1.0);
    }
    // Avoid tracing the head on the entire card including distant corners.
    vec3 miss=cross(p,eye);
    if(dot(miss,miss)>2.1) return stem;
    vec3 up=normalize(vec3(cos(rot)*(tulip ? 0.13 : 0.39),1.0,sin(rot)*0.31));
    vec3 ex=normalize(cross(up,vec3(0,0,1)));
    vec3 ez=cross(ex,up);
    int count=poppy ? 5 : (dandelion ? 23 : (corn ? 14 : (daisy ? 15 :
              (tulip ? 6 : (globe ? 21 : 4)))));
    float width=poppy ? 0.55 : (dandelion ? 0.115 : (corn ? 0.16 :
                (daisy ? 0.142 : (tulip ? 0.38 : (globe ? 0.21 : 0.30)))));
    float pitch=poppy ? 0.43 : (dandelion ? 0.30 : (corn ? 0.29 :
                (daisy ? 0.03 : (tulip ? 1.09 : 0.25))));
    float best=-100.0;
    vec3 color=vec3(0),normal=up;
    for(int i=0;i<23;i++) {
        if(i>=count) break;
        float f=float(i);
        float rand=fract(seed*7.19+f*0.618034);
        float inner=mod(f,2.0);
        float turn=rot+(f+0.14*rand)*(6.2831853/float(count));
        float tilt=pitch+(rand-0.5)*0.33+inner*(dandelion ? 0.55 : 0.19);
        if(globe) {
            turn=rot+f*2.399963;
            tilt=asin((f+0.5)*(2.0/float(count))-1.0);
        }
        vec3 outward=ex*cos(turn)+ez*sin(turn);
        vec3 along=outward*cos(tilt)+up*sin(tilt);
        vec3 side=cross(outward,up);
        vec3 top=cross(side,along);
        mat3 frame=mat3(along,side,top);
        float lengthScale=1.0+0.12*rand-0.115*inner;
        vec3 center=along*(0.54*lengthScale)+up*(0.042*inner);
        if(tulip) center+=0.18*outward;
        if(globe) center=up*0.58+along*0.57;
        vec3 axes=vec3((globe ? 0.25 : (tulip ? 0.66 : 0.46))*lengthScale,
                       width*(1.0-0.15*rand),globe ? 0.16 : (poppy || tulip ? 0.112 : 0.065));
        vec3 hit;
        if(!hnFloretHit(transpose(frame)*(p-center),transpose(frame)*eye,axes,best,hit)) continue;
        float t=hit.x*0.5+0.5;
        float vein=hit.y*(corn ? 16.0 : 10.0)+1.35*hit.x+rand;
        float ribs=fine*(sin(vein)+0.43*sin(2.6*vein+hit.x));
        vec3 surface=hit/axes;
        surface.y+=ribs*(poppy ? 2.1 : 1.45);
        normal=normalize(frame*surface);
        float glint=smoothstep(0.53,1.0,abs(hit.y));
        hnPetalTransmission=0.24+0.31*t+0.19*glint;
        float shade=0.66+0.32*t+0.085*rand+0.067*ribs+0.115*glint;
        if(poppy) shade*=0.39+0.61*smoothstep(0.0,0.46,t);
        color=pigment*shade;
    }
    if(globe) {
        // The florets grow out of a spherical umbel. A continuous inner
        // bloom fills the space between the tips from every direction.
        vec3 hit;
        if(hnFloretHit(p-up*0.58,eye,vec3(0.614),best,hit)) {
            hnPetalTransmission=0.23;
            normal=normalize(hit);
            vec3 fleck=cos(17.0*normal+2.0*sin(13.0*normal.yzx));
            float bud=smoothstep(0.17,0.88,dot(fleck,vec3(0.35)));
            color=pigment*(0.69+0.13*dot(normal,up)+0.21*bud*fine);
            normal=normalize(normal+0.17*fleck*fine);
        }
    }
    if(tulip) {
        // A second, tighter cup joins the tall petals to the stem. Its
        // darker throat stays visible when looking into the blossom.
        vec3 hit;
        vec3 axes=vec3(0.315,0.47,0.315);
        mat3 frame=mat3(ex,up,ez);
        if(hnFloretHit(transpose(frame)*(p-0.33*up),transpose(frame)*eye,axes,best,hit)) {
            hnPetalTransmission=0.27;
            normal=normalize(frame*(hit/axes));
            color=pigment*(0.79-0.41*smoothstep(0.16,0.97,hit.y));
        }
    } else if(!globe) {
        float disk=daisy ? 0.318 : (corn ? 0.303 : (dandelion ? 0.40 : 0.247));
        vec3 axes=vec3(disk,daisy ? 0.20 : 0.27,disk);
        mat3 frame=mat3(ex,up,ez);
        vec3 hit;
        if(hnFloretHit(transpose(frame)*(p-0.075*up),transpose(frame)*eye,axes,best,hit)) {
            hnPetalTransmission=0.12;
            normal=normalize(frame*(hit/axes));
            float pollen=0.5+0.5*fine*sin(24.0*hit.x+sin(32.0*hit.z))*cos(26.0*hit.z);
            color=poppy ? mix(vec3(0.115,0.05,0.074),vec3(0.42,0.264,0.115),pollen)
                  : (corn ? pigment*vec3(0.57,0.34,0.62) :
                     mix(vec3(0.85,0.452,0.053),vec3(1.0,0.856,0.237),pollen));
            // Seen from below, the receptacle is wrapped by green sepals.
            float calyx=1.0-smoothstep(-0.64,-0.13,hit.y);
            color=mix(color,vec3(0.29,0.41,0.13)*(0.80+0.31*pollen),calyx);
        }
    }
    if(best< -90.0 || stalk.depth>best*radius) return stem;
    hnFlowerSurface=true;
    n=normal;
    return vec4(clamp(color,0.0,1.0),1.0);
}
