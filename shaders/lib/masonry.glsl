// Running bond in projected block coordinates. The same distance field
// drives the relief ray, displaced vertices, mortar and rounded face normals.
// No derivatives or texture dependencies, including in tessellation stages.
bool hnMasonry(int id) { return id>=165 && id<=169; }
float hnMasonryDepth(int id) { return id==168 ? 0.043 : 0.068; }

// x is the distance inside a dressed edge in stone units, y the block
// seed, z the weathering and w the normalized height above the bed.
vec4 hnMasonryCourse(int id,vec2 uv,out vec2 slope) {
    float units=id==168 ? 2.0 : 1.0;
    vec2 p=uv*units*vec2(1,2);
    p.x+=0.5*mod(floor(p.y),2.0);
    vec2 cell=floor(p);
    float seed=hnHash(cell+vec2(4,11));
    vec2 local=(fract(p)-0.5)*vec2(1,0.5);
    // A small radius prevents a four-way knife edge. Each stone has
    // its own cut, but the mortar floor stays continuous between cells.
    vec2 inset=vec2(0.5,0.25)-abs(local);
    float radius=0.033+0.035*seed;
    vec2 corner=max(radius-inset,vec2(0.0));
    float r=length(corner);
    float edge=max(radius,min(inset.x,inset.y))-r;
    vec2 axis=inset.x<inset.y ? vec2(1,0) : vec2(0,1);
    vec2 inward=-sign(local)*(r>1e-5 ? corner/r : axis);
    float wear=hnNoise(mat2(13.0,8.0,-8.0,13.0)*uv*units+3.74);
    float chip=smoothstep(0.57,0.89,wear);
    edge+=0.008*(0.5-wear)-0.012*chip-0.004*seed;

    if(id==167) {
        // Broken stone has an irregular through-check and a shorter fork,
        // with a different direction, origin and junction on each block.
        float split=hnHash(cell+vec2(39,-7));
        float rake=hnHash(cell+vec2(12,31));
        float lean=2.12*(rake-0.5);
        float turn=split>0.5 ? 1.0 : -1.0;
        float bend=(local.y-0.28*(seed-0.5))*turn;
        float shear=0.27*(split-0.44);
        float ripple=hnNoise(uv*57.0+1.9*wear)-0.5;
        float line=local.x+lean*local.y-0.66*(seed-0.5)
                  +shear*abs(bend)+0.063*(wear-0.5)+0.013*ripple;
        float angle=(seed<0.5 ? -1.0 : 1.0)*(0.56+0.84*rake);
        float branch=line-angle*bend;
        // Narrow the secondary check until it terminates inside the face.
        float fade=smoothstep(0.035,0.065+0.21*split,bend);
        bool fork=bend>0.0 && abs(branch)+fade*0.019<abs(line);
        float trace=fork ? branch : line;
        float crack=0.006+2.21*abs(trace)+(fork ? 0.043*fade : 0.0);
        if(crack<edge) {
            edge=crack;
            float dy=lean+(shear*sign(bend)-(fork ? angle : 0.0))*turn;
            inward=sign(trace)*normalize(vec2(1.0,dy));
        }
    }

    // The undisplaced wall cuts through the shoulder, leaving solid
    // material on *both* sides of the original plane. Retain a little
    // arch across the dressed face and vary the setting of each brick.
    float width=0.045+0.011*seed;
    float t=clamp((edge-0.012)/width,0.0,1.0);
    float bed=0.185+0.057*(wear-0.5);
    float camber=1.0-dot(local*vec2(1.4,2.8),local*vec2(1.4,2.8));
    float crown=0.711+0.116*(seed-0.5)+0.045*(wear-0.5)+0.054*camber;
    slope=inward*((crown-bed)*6.0*t*(1.0-t)*units*hnMasonryDepth(id)/width);
    return vec4(edge,seed,wear,mix(bed,crown,t*t*(3.0-2.0*t)));
}

float hnMasonryHeight(int id,vec2 uv) {
    vec2 unused;
    return hnMasonryCourse(id,uv,unused).w;
}

void hnMasonryMaterial(int id,vec3 world,vec3 face,float pixel,inout vec3 base,
                        inout vec3 n,inout float ao,inout vec4 optical,inout vec4 properties) {
    if(optical.a>=0.0 || !hnMasonry(id)) return;
    bool clay=id==168;
    bool slate=id==169;
    vec3 u=abs(face.x)>0.7 ? vec3(0,0,1) : vec3(1,0,0);
    vec3 v=abs(face.y)>0.7 ? vec3(0,0,1) : vec3(0,1,0);
    vec2 uv=vec2(dot(world,u),dot(world,v));
    vec2 slope;
    vec4 course=hnMasonryCourse(id,uv,slope);
    float edge=course.x, seed=course.y, wear=course.z;
    float footprint=pixel*(clay ? 2.0 : 1.0);
    float resolved=1.0-smoothstep(0.045,0.20,footprint);
    float medium=1.0-smoothstep(0.009,0.042,footprint);
    float fine=1.0-smoothstep(0.003,0.012,footprint);
    float blur=min(0.042,footprint*0.54);
    float dressed=smoothstep(0.013-blur,0.030+blur,edge);
    // Integrate very distant courses toward their mean coverage rather
    // than growing the joint to match the projected area of a pixel.
    float masonry=mix(0.86,dressed,resolved);
    float recess=(1.0-smoothstep(0.012,0.061,edge))*resolved;
    float hue=(seed-0.5)*resolved;
    vec2 q=mat2(0.8,0.6,-0.6,0.8)*uv;
    float vein=hnNoise(q*vec2(3.6,6.1)+0.29*seed);
    float grit=0.5, pores=0.5, bedding=0.5;
    vec2 detail=vec2(0.0);
    if(medium>0.0) grit=hnNoise(q*vec2(39.0,51.0)+1.9*vein);
    if(fine>0.0) {
        // Keep pore cells smaller than the mineral grain. Large local
        // distortions fold the cells into shiny curls on dark deepslate.
        vec2 grainPos=uv*121.0+vec2(1.23,0.79)*grit+vec2(0.85,-1.3)*wear;
        pores=hnNoise(grainPos);
        detail=fine*(vec2(hnNoise(grainPos+vec2(0.62,0)),hnNoise(grainPos+vec2(0,0.62)))-pores);
        // A faint line of bedding follows each stone's own mineral layers.
        bedding=hnNoise(uv*vec2(6.1,82.0)+vec2(31.1*seed,2.9*vein+wear));
    }
    float grain=(grit-0.5)*medium;
    float pit=smoothstep(0.71,0.91,pores)*fine;
    float fleck=smoothstep(0.72,0.93,grit)*medium;

    // Choose stone and fired clay in linear light. Do not multiply by a
    // second set of the sprite's painted joints or pre-baked edge shadows.
    vec3 body=slate ? vec3(0.069,0.069,0.084) : vec3(0.206,0.205,0.193);
    if(clay) body=vec3(0.284,0.074,0.043)*mix(vec3(1),vec3(1.11,1.50,1.23),seed*seed);
    body*=1.0+vec3(0.43,0.34,0.26)*hue+0.26*(vein-0.5)+0.19*(wear-0.5)*medium;
    body*=1.0+fine*(bedding-0.5)*(slate ? 0.39 : 0.23);
    vec3 lime=clay ? vec3(0.405,0.366,0.292) :
                    (slate ? vec3(0.053,0.052,0.064) : vec3(0.135,0.128,0.112));
    vec3 pigment=mix(lime,body,masonry);
    pigment*=1.0+grain*mix(0.68,0.37,masonry)+0.22*(pores-0.5)*fine-0.38*pit;
    pigment+=vec3(0.052,0.049,0.041)*fleck;
    float moss=0.0;
    if(id==166) {
        // Growth first follows damp joints, then creeps across the face.
        float damp=hnNoise(uv*3.9+vec2(19.1,4.9));
        float cover=0.57*damp+0.26*wear+0.22*grit+0.17*recess+0.21*grain+0.14*pores-0.064;
        moss=mix(0.35,smoothstep(0.445,0.64,cover),resolved);
        vec3 green=mix(vec3(0.019,0.035,0.008),vec3(0.116,0.184,0.039),grit);
        pigment=mix(pigment,green*(0.56+0.87*pores),moss);
    }
    // Retain a little tint from the sprite while rejecting its dark seams.
    vec3 tint=clamp(base/max(hnLuma(base),0.015),vec3(0.73),vec3(1.27));
    base=clamp(pigment*mix(vec3(1),tint,0.09),0.0,1.0);
    ao*=1.0-recess*(clay ? 0.25 : 0.34)*(1.0-0.42*moss)-0.094*pit;

    // Keep the bevel directional under changing light. A chipped mineral
    // grain breaks up a broad highlight without a painted white outline.
    // Average the steep lip with its flatter unresolved facets. This
    // keeps sky fill on the downhill shoulder without flattening the bed.
    slope*=(1.0-smoothstep(0.010,0.060,footprint))*inversesqrt(1.0+0.64*dot(slope,slope));
    slope+=detail*mix(0.64,0.34,masonry)+vec2(0.095,-0.13)*hue;
    n=normalize(n-u*slope.x-v*slope.y);
    float rough=mix(0.91,slate ? 0.61 : (clay ? 0.79 : 0.72),masonry);
    rough=mix(rough,0.95,moss)+0.15*grain+0.08*pit;
    float porosity=mix(0.92,clay ? 0.78 : (slate ? 0.28 : 0.56),masonry);
    optical=vec4(vec3(mix(0.041,0.028,moss)),clamp(rough,0.42,0.99));
    properties=vec4(0.0,mix(porosity,0.95,moss),0.07*moss,0.0);
}
