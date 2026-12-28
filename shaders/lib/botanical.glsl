// Terrain and shadow use the same contour in the moving sprite's UV space.
// Exclude crops, seagrass and material IDs without a known cutout layout.
vec4 hnBotanical(int id,vec2 uv,vec2 center,vec2 halfTile,vec3 relative,vec4 original) {
    if(id>=170 && id<=183) id=120;
    if(id==196) id=105;
    if(id==192 || id==194) id=130;
    if(id==193 || id==195) id=131;
    if(!(id==105 || (id>=117 && id<=120) || (id>=130 && id<=132))) return original;
    float d2=dot(relative,relative);
    if(d2>=144.0) return original;
    vec2 size=vec2(textureSize(gtexture,0));
    if(any(greaterThan(abs(2.0*halfTile*size-16.0),vec2(0.45)))) return original;
    ivec2 lo=ivec2(round((center-halfTile)*size));
    ivec2 hi=ivec2(round((center+halfTile)*size))-1;
    if(any(lessThan(lo,ivec2(0))) || any(greaterThanEqual(hi,ivec2(size))) ||
       any(notEqual(hi-lo,ivec2(15)))) return original;

    // Work in the sprite frame so the contour travels with the plant.
    // Keep the irregularity below 1/16 of a texel. Tall halves must meet
    // exactly, with neither end of the cut wobbling across its neighbour.
    float closeUp=1.0-smoothstep(16.0,144.0,d2);
    vec2 p=uv*size-vec2(lo)-0.5;
    float bend=closeUp;
    if(id==130 || id==131)
        bend*=smoothstep(0.0625,1.0,min(p.y+0.5,15.5-p.y));
    p.x+=bend*0.056*sin(p.y*2.38+0.7);
    p.y+=bend*0.037*sin(p.x*3.14+0.83);
    p=clamp(p,vec2(0.0),vec2(15.0));
    ivec2 a=lo+ivec2(floor(p)),b=min(a+1,hi);
    vec4 tl=texelFetch(gtexture,a,0),tr=texelFetch(gtexture,ivec2(b.x,a.y),0);
    vec4 bl=texelFetch(gtexture,ivec2(a.x,b.y),0),br=texelFetch(gtexture,b,0);
    vec4 alpha=vec4(tl.a,tr.a,bl.a,br.a);
    if(any(greaterThan(min(alpha,1.0-alpha),vec4(0.001)))) return original;
    float count=dot(alpha,vec4(1.0));
    if(count<0.5) return vec4(0.0);

    // Shape only exposed tissue. A blade points toward the empty texel
    // above it. Lateral notches follow the outline of the drawn petals.
    // The full stem and every internal pigment boundary stay in place.
    bool grass=id==105 || id==130 || id==131;
    if(count<3.5) {
        vec2 t=clamp((fract(p)-0.5)/max(closeUp,0.0001)+0.5,0.0,1.0);
        vec2 edge=vec2(mix(tr.a-tl.a,br.a-bl.a,t.y),mix(bl.a-tl.a,br.a-tr.a,t.x));
        vec2 k=t*t*(3.0-2.0*t);
        float mask=mix(mix(tl.a,tr.a,k.x),mix(bl.a,br.a,k.x),k.y);
        float cut=0.0;
        if(grass) {
            float bias=0.112*sin(2.17*p.x+1.51*p.y);
            float shoulder=abs(fract(p.x+0.5+bias)-0.5)*2.0;
            cut=max(0.0,edge.y)*(0.85*shoulder-0.48);
        } else {
            // Unequal scallops cut across long straight runs. Use a
            // broader arc for leaves and a tighter curl on petal rims.
            float rate=id==120 ? 4.68 : 3.42;
            vec2 lobe=cos(p.yx*rate+0.86*sin(2.54*p.xy+1.25*p.yx));
            cut=dot(abs(edge),vec2(0.164)-0.35*lobe*lobe)
               +0.094*dot(edge,lobe);
        }
        if(id==120 && count==2.0 && edge.y==0.0) {
            vec3 rgb=tl.rgb*tl.a+tr.rgb*tr.a+bl.rgb*bl.a+br.rgb*br.a;
            if(rgb.g>max(rgb.r,rgb.b)) cut=0.0;
        }
        vec2 interior=4.0*t*(1.0-t);
        float coverage=mask+0.066*(2.0-count)*interior.x*interior.y;
        if(coverage<clamp(0.5+bend*cut,0.04,0.96)) return vec4(0.0);
    }
    float support=closeUp*0.33;
    vec2 f=clamp((fract(p)-0.5)/max(support,0.0001)+0.5,0.0,1.0);
    vec2 w=f*f*(3.0-2.0*f);
    vec4 cover=vec4(1.0-w.x,w.x,1.0-w.x,w.x)*vec4(1.0-w.y,1.0-w.y,w.y,w.y)*alpha;
    float density=dot(cover,vec4(1.0));
    // Tips can protrude beyond the narrower color filter. In that case
    // gather pigment only from opaque neighbours in the same cell.
    if(density<0.001) {
        vec2 t=fract(p);
        cover=vec4(1.0-t.x,t.x,1.0-t.x,t.x)*vec4(1.0-t.y,1.0-t.y,t.y,t.y)*alpha;
        density=dot(cover,vec4(1.0));
    }

    // Preserve drawn boundaries between adjoining petals, pollen and
    // stems. Low-contrast colours retain a gentle blend. Tighten the
    // weights where the visible samples disagree, keeping the same edge
    // location and ignoring the pigment of transparent padding entirely.
    mat4x3 colors=mat4x3(tl.rgb,tr.rgb,bl.rgb,br.rgb);
    vec4 weights=cover/max(density,0.001);
    vec3 mean=colors*weights;
    vec3 moment=matrixCompMult(colors,colors)*weights;
    float contrast=smoothstep(0.001,0.024,dot(moment-mean*mean,vec3(1.0)));
    vec4 crisp=weights*weights;
    crisp*=crisp;
    crisp/=max(dot(crisp,vec4(1.0)),0.001);
    vec3 pigment=mix(mean,colors*crisp,contrast);
    return vec4(pigment,1.0);
}
