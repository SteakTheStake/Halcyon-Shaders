// Terrain and shadow use the same contour in the moving sprite's UV space.
// Exclude crops, seagrass and material IDs without a known cutout layout.
vec4 hnBotanical(int id,vec2 uv,vec2 center,vec2 halfTile,vec3 relative,vec4 original) {
    if(!(id==105 || (id>=117 && id<=120) || (id>=130 && id<=132))) return original;
    float d2=dot(relative,relative);
    if(d2>=144.0) return original;
    vec2 size=vec2(textureSize(gtexture,0));
    if(any(greaterThan(abs(2.0*halfTile*size-16.0),vec2(0.45)))) return original;
    ivec2 lo=ivec2(round((center-halfTile)*size));
    ivec2 hi=ivec2(round((center+halfTile)*size))-1;
    if(any(lessThan(lo,ivec2(0))) || any(greaterThanEqual(hi,ivec2(size))) ||
       any(notEqual(hi-lo,ivec2(15)))) return original;

    // Two small area-preserving shears soften long straight petal edges.
    // Use local coordinates before perturbing so adjacent tiles cannot bleed.
    float closeUp=1.0-smoothstep(16.0,144.0,d2);
    vec2 p=uv*size-vec2(lo)-0.5;
    p.x+=closeUp*0.092*sin(p.y*2.38+0.7);
    p.y+=closeUp*0.067*sin(p.x*3.14+0.83);
    p=clamp(p,vec2(0.0),vec2(15.0));
    ivec2 a=lo+ivec2(floor(p)),b=min(a+1,hi);
    vec4 tl=texelFetch(gtexture,a,0),tr=texelFetch(gtexture,ivec2(b.x,a.y),0);
    vec4 bl=texelFetch(gtexture,ivec2(a.x,b.y),0),br=texelFetch(gtexture,b,0);
    vec4 alpha=vec4(tl.a,tr.a,bl.a,br.a);
    if(any(greaterThan(min(alpha,1.0-alpha),vec4(0.001)))) return original;
    float count=dot(alpha,vec4(1.0));
    if(count<0.5) return vec4(0.0);

    // Narrow the interpolation interval to recover the original silhouette
    // at distance. A single opaque corner under a cubic kernel would lose
    // area at the 50% threshold. Compensate it inside the four-tap cell
    // and apply the opposite correction to an isolated transparent corner.
    vec2 f=clamp((fract(p)-0.5)/max(closeUp,0.0001)+0.5,0.0,1.0);
    vec2 w=f*f*(3.0-2.0*f);
    vec4 cover=vec4(1.0-w.x,w.x,1.0-w.x,w.x)*vec4(1.0-w.y,1.0-w.y,w.y,w.y)*alpha;
    float density=dot(cover,vec4(1.0));
    vec2 interior=4.0*f*(1.0-f);
    if(density+0.137*(2.0-count)*interior.x*interior.y<0.5) return vec4(0.0);

    // Only opaque samples carry pigment. Never let the transparent RGB
    // padding introduce colored or black rims on a backlit silhouette.
    vec3 pigment=mat4x3(tl.rgb,tr.rgb,bl.rgb,br.rgb)*cover/max(density,0.001);
    #ifndef HN_BOTANICAL_CASTER
        // Petal folds stay in local sprite space through gusts. Lower green
        // stems keep the upright fibres supplied by the plant shader.
        if(id==120) {
            vec2 r=p-vec2(7.5,6.0);
            float radius=length(r);
            float tissue=1.0-smoothstep(0.015,0.12,pigment.g-max(pigment.r,pigment.b));
            float fade=closeUp*tissue*smoothstep(0.49,1.6,radius);
            float a=atan(r.y,radius<0.45 ? 1.0 : r.x);
            float pleat=cos(11.0*a+0.6*sin(5.0*a)+0.26*radius);
            float ribs=cos(33.0*a+1.7*sin(5.0*a)+0.63*radius);
            pigment*=1.0+fade*(0.066*pleat+0.041*ribs-0.16*smoothstep(0.69,1.0,-pleat));
        }
    #endif
    return vec4(pigment,1.0);
}
