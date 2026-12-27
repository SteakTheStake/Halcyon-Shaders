// The caster writes material in the high byte and turf tint in GRB order.
// Only the terrain pass reads the completed map. No in-draw dependencies.
uniform usampler3D hnSoilMap;
const ivec3 hnSoilOrigin=ivec3(32,16,32);
const ivec3 hnSoilUp=ivec3(0,1,0);

bool hnUprightBark(int id) { return id==115 || id==140; }
bool hnRootBed(int id) { return id==135 || id==136; }
bool hnBeach(int id) { return id==111 || id==156; }

int hnSoilID(ivec3 cell) {
    return int(texelFetch(hnSoilMap,cell,0).r>>24u);
}

float hnSoilFade(ivec3 cell,vec3 relative) {
    // Leave room for a neighbor, its foundation and another log above it.
    if(any(lessThan(cell,ivec3(2))) ||
       any(greaterThanEqual(cell,textureSize(hnSoilMap,0)-ivec3(2)))) return 0.0;
    return (1.0-smoothstep(19.0,28.0,length(relative.xz)))*
           (1.0-smoothstep(9.0,13.0,abs(relative.y)));
}

bool hnGroundedLog(ivec3 logCell,int bed) {
    if(bed!=0) return hnRootBed(bed);
    // A completely buried block emits no vertices. Infer a buried base
    // only below a second upright log with soil on at least two sides.
    if(!hnUprightBark(hnSoilID(logCell+hnSoilUp))) return false;
    ivec3 b=logCell-hnSoilUp;
    int count=int(hnRootBed(hnSoilID(b+ivec3(1,0,0))))+
              int(hnRootBed(hnSoilID(b-ivec3(1,0,0))))+
              int(hnRootBed(hnSoilID(b+ivec3(0,0,1))))+
              int(hnRootBed(hnSoilID(b-ivec3(0,0,1))));
    return count>=2;
}

#ifdef HN_GROUND_VERTEX
vec3 hnRootFlare(vec3 relative,vec3 toCenter) {
    if(toCenter.y<0.48) return vec3(0.0);
    ivec3 cell=ivec3(floor(relative+fract(cameraPosition)+toCenter))+hnSoilOrigin;
    float fade=hnSoilFade(cell,relative);
    if(fade<=0.0 || !hnGroundedLog(cell,hnSoilID(cell-hnSoilUp))) return vec3(0.0);
    // Every copy of a bottom corner moves identically, including end grain.
    // Pin shared edges within multi-block trunks so adjacent quads stay joined.
    vec2 dir=-sign(toCenter.xz);
    if(hnUprightBark(hnSoilID(cell+ivec3(int(dir.x),0,0)))) dir.x=0.0;
    if(hnUprightBark(hnSoilID(cell+ivec3(0,0,int(dir.y))))) dir.y=0.0;
    return vec3(0.15*dir.x,-0.034,0.15*dir.y)*fade;
}
#else
vec3 hnTurfColor(uint bits) {
    vec3 rgb=vec3((uvec3(bits)>>uvec3(8u,16u,0u))&uvec3(255u))/255.0;
    if(max(rgb.r,rgb.g)-rgb.b<0.045) rgb=vec3(0.52,0.71,0.29);
    // Match the grey tile and the olive bias applied by hnSurfaceDetail.
    vec3 turf=max(hnLinear(rgb)*vec3(0.43,0.255,0.31),vec3(0.025,0.032,0.016));
    return mix(turf,vec3(hnLuma(turf)),0.11);
}

void hnGroundEdges(int id,vec3 relative,vec3 face,float pixel,inout vec3 base,inout vec3 n) {
    if(face.y<0.95 || pixel>=0.08 || !(hnRootBed(id) || hnBeach(id) || id==110)) return;
    vec3 local=relative+fract(cameraPosition);
    // Top displacement is much smaller than a quarter block. Bias inward
    // before taking the cell index so peaks remain in the correct layer.
    ivec3 cell=ivec3(floor(local-vec3(0,0.25,0)))+hnSoilOrigin;
    float fade=hnSoilFade(cell,relative)*(1.0-smoothstep(0.023,0.08,pixel));
    if(fade<=0.0) return;
    // Soul sand borrows the sand relief ID only in the terrain pass.
    // Confirm the original material before permitting beach pigments.
    if(hnBeach(id) && hnSoilID(cell)!=id) return;
    vec2 p=local.xz-vec2(cell.xz-hnSoilOrigin.xz)-0.5;
    vec2 world=mod(mod(floor(cameraPosition.xz),1024.0)+floor(local.xz)+256.0,1024.0);
    world=256.0-abs(world+fract(local.xz)-512.0);
    float aa=clamp(pixel*0.65,0.001,0.026);
    // The far two sides only matter for long roots. Don't pay for the extra
    // neighbor lookup on stone, sand or terrain beyond the root footprint.
    for(int k=0;k<4;++k) {
        if(k>=2 && !hnRootBed(id)) break;
        vec2 axis=k%2==0 ? vec2(1,0) : vec2(0,1);
        vec2 tangent=axis.yx;
        float across=dot(axis,p);
        axis*=(across<0.0 ? -1.0 : 1.0)*(k<2 ? 1.0 : -1.0);
        float d=0.5-dot(axis,p);
        if(d>=0.73 || (!hnRootBed(id) && d>=0.31)) continue;
        ivec3 next=cell+ivec3(int(axis.x),0,int(axis.y));
        int above=hnSoilID(next+hnSoilUp);
        if(d>=0.31 && !hnUprightBark(above)) continue;
        uint bits=texelFetch(hnSoilMap,next,0).r;
        int neighbor=int(bits>>24u);
        if(!hnRootBed(id) && neighbor!=135) continue;
        float along=dot(tangent,p);
        #if HN_LABPBR == 0
        if(hnRootBed(id) && hnUprightBark(above) && hnGroundedLog(next+hnSoilUp,neighbor)) {
            // Two irregular buttresses per face. Bend in the direction of
            // growth, then occasionally split a thin strand off the flank.
            vec2 trunk=mod(mod(floor(cameraPosition.xz),1024.0)+vec2(next.xz-hnSoilOrigin.xz),1024.0);
            float seed=hnHash(trunk+13.6*axis);
            float furrow=hnNoise(world*9.7);
            float thatch=hnNoise(mat2(0.6,0.8,-0.8,0.6)*world*48.5);
            float reach=d+0.116*(furrow-0.5)+0.065*(thatch-0.5);
            float collar=1.0-smoothstep(0.11,0.39,reach);
            float mask=fade*(1.0-smoothstep(0.38,0.50,abs(along)));
            vec3 loam=mix(base*0.53,vec3(0.058,0.032,0.015)*(0.40+1.16*thatch),0.63);
            base=mix(base,loam,mask*collar);
            for(int r=0;r<2;++r) {
                float side=r==0 ? -1.0 : 1.0;
                float luck=hnHash(trunk+axis*7.5+side*2.4);
                float span=0.42+0.28*luck;
                float t=clamp((d-0.09)/(span-0.09),0.0,1.0);
                float twist=hnNoise(vec2(5.8*d+luck,seed*63.0+side*2.8))-0.5;
                float q=along-side*(0.064+0.156*luck+d*(0.34*seed-0.06));
                q+=0.135*twist+0.032*(furrow-0.5)+0.009*(thatch-0.5);
                float width=(0.054+0.045*seed)*(1.0-t)*(1.0-t)+0.009;
                float fork=q+side*0.39*max(0.0,d-0.30-0.09*seed);
                float edge=min(abs(q)-width,abs(fork)-width*0.38);
                float bank=mask*(1.0-smoothstep(0.72,1.0,t));
                float root=bank*(1.0-smoothstep(-aa,aa,edge));
                root*=1.0-smoothstep(0.55,0.92,thatch+0.31*t-0.24*furrow);
                float flute=hnNoise(vec2(q*183.0,d*16.0+seed));
                float grain=hnNoise(vec2(q*95.0+2.1*flute,d*71.0));
                float crown=1.0-smoothstep(0.0,width,abs(q));
                float rib=0.41+0.49*crown+0.73*(flute-0.5)+0.24*thatch+0.53*(grain-0.5);
                base*=1.0-0.49*bank*(1.0-smoothstep(-aa,0.026+aa,edge));
                base=mix(base,vec3(0.093,0.052,0.027)*max(0.09,rib),root);
                n.xz+=root*tangent*(0.46*clamp(q/width,-1.0,1.0)+0.23*(flute-0.5));
            }
            base*=1.0-0.66*mask*(1.0-smoothstep(0.12,0.245,reach));
            n.xz+=0.11*axis*mask*collar;
            continue;
        }
        #endif
        if(above==0 && ((id==135 && hnBeach(neighbor)) || (hnBeach(id) && neighbor==135))) {
            // Both sides share a signed distance and pigments. Restore the
            // original grain outside the narrow strip where they overlap.
            if(d>=0.31) continue;
            uint turf=id==135 ? texelFetch(hnSoilMap,cell,0).r : bits;
            if(int(turf>>24u)!=135) continue;
            int sand=id==135 ? neighbor : id;
            vec3 ochre=sand==156 ? vec3(0.53,0.184,0.057) : vec3(0.697,0.608,0.392);
            vec2 seam=mat2(0.6,0.8,-0.8,0.6)*world;
            float drift=hnNoise(seam*5.8);
            float fleck=hnNoise(seam*36.0+drift);
            float grit=hnNoise(world*103.0+fleck);
            fleck=mix(fleck,0.5,smoothstep(0.007,0.029,pixel));
            grit=mix(grit,0.5,smoothstep(0.003,0.012,pixel));
            float sd=(id==135 ? -d : d)+0.27*(drift-0.50)+0.113*(fleck-0.5)+0.082*(grit-0.5);
            float beach=smoothstep(-0.067-aa,0.067+aa,sd);
            vec3 turfColor=hnTurfColor(turf)*(0.50+0.54*fleck+0.46*grit);
            #if HN_FOUNDRY == 1
                if(pixel<0.016 && all(equal(textureSize(hnFoundry,0),ivec2(1024)))) {
                    vec2 q=mat2(0.8,0.6,-0.6,0.8)*world;
                    float bank=hnNoise(q*vec2(0.83,0.69))-0.5;
                    vec4 fibers=hnFoundrySample(ivec2(0,1),q*0.38+bank*vec2(0.082,-0.057));
                    turfColor*=1.0+1.12*(fibers.b-0.459)*(1.0-smoothstep(0.005,0.016,pixel));
                }
            #endif
            // Carry pigment across the border but preserve the original
            // material on its own side wherever it is already visible.
            float original=smoothstep(0.0,0.089,d);
            if(id==135) turfColor=mix(turfColor,base,original);
            else ochre=mix(ochre,base,original);
            vec3 mixColor=mix(turfColor,ochre*(1.0+(0.18*(fleck-0.5)+0.29*(grit-0.5))*(1.0-original)),beach);
            base=mix(base,mixColor,fade*(1.0-smoothstep(0.14,0.30,d)));
        } else if(above==0 && ((id==110 && neighbor==135) || (id==135 && neighbor==110))) {
            // A ragged strip of dark, broken soil ties both substrates
            // together. Let leaning clumps cast a narrow shadow onto stone.
            float bank=hnNoise(world*7.4);
            float grit=hnNoise(world*58.0+0.78*bank);
            float contact=(id==135 ? -d : d)-0.079*bank+0.064*(grit-0.5);
            if(id==135) {
                if(hnSoilID(cell+hnSoilUp)!=0) continue;
                base*=1.0-0.37*fade*smoothstep(-0.105,-0.008,contact);
                continue;
            }
            vec3 turf=hnTurfColor(bits);
            float coat=fade*(1.0-smoothstep(-0.025-aa,0.032+aa,contact));
            vec3 earth=mix(vec3(0.063,0.036,0.016),turf,smoothstep(0.24,0.78,bank+0.36*grit));
            base=mix(base,earth*(0.44+0.91*grit),coat);
            base*=1.0-0.27*fade*(1.0-smoothstep(-0.005,0.062,abs(contact)));
            float u=dot(tangent,world);
            float edge=floor(dot(axis,world)+0.5);
            float lean=hnNoise(vec2(u*3.7,edge+0.33))-0.5;
            for(int j=0;j<2;++j) {
                float sweep=j==0 ? -0.35 : 0.33;
                float freq=j==0 ? 26.0 : 37.0;
                float s=(u+d*(1.05*lean+sweep)+d*d*(0.6*lean-2.2*sweep))*freq+float(j)*0.537;
                float seed=hnHash(vec2(floor(s),edge+sweep));
                float twist=hnHash(vec2(edge,floor(s)+sweep));
                float tuft=hnNoise(vec2(floor(s)*0.247,edge+1.43*sweep));
                float len=0.018+0.122*seed*seed+0.14*tuft*tuft;
                float side=(fract(s)-0.5+(0.46-3.9*d)*(twist-0.5))/freq;
                float width=(0.0026+0.005*tuft+0.0028*(twist-0.5))*(1.0-smoothstep(0.0,len,d));
                float density=fade*smoothstep(0.23,0.61,tuft+0.27*seed)*
                              (1.0-smoothstep(0.007,0.023,pixel));
                float blade=density*(1.0-smoothstep(width-aa,width+aa,abs(side)))*
                            (1.0-smoothstep(len-aa,len+aa,d));
                float cast=density*(1.0-smoothstep(0.0,width+aa+0.006,abs(side-0.005)))*
                           (1.0-smoothstep(len-0.012,len+0.018,d));
                base*=1.0-0.53*cast;
                vec3 straw=mix(turf*vec3(0.58,0.68,0.47),turf*vec3(1.61,1.39,0.97),seed);
                base=mix(base,straw*(0.62+0.58*d/len+0.33*grit),blade);
                n.xz+=blade*(0.22*tangent*clamp(side/0.007,-1.0,1.0)-0.12*axis);
            }
        }
    }
    n=normalize(n);
}
#endif
