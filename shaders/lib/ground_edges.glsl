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

// Seed each trunk once in world cells. Integer arithmetic keeps the mesh
// and its growth on the ground in phase across shader stages and chunks.
float hnRootSeed(ivec3 cell) {
    uvec2 q=uvec2(ivec2(floor(cameraPosition.xz))+cell.xz-hnSoilOrigin.xz);
    uint bits=q.x*1597334677u+q.y*3812015801u;
    bits=(bits^(bits>>16u))*2246822519u;
    return float(bits&65535u)/65536.0;
}

// Each of seven sectors can grow one reinforced rib. Shift the phase before
// partitioning so that the lobes are never lined up with the block axes.
// x is distance from the rib, y its vigor, z its strength at this angle.
vec3 hnRootLobe(vec2 dir,float seed) {
    float angle=atan(dir.y,dir.x);
    float turn=angle*1.11408460+seed*7.0+0.20*sin(2.0*angle+seed*15.0);
    float sector=mod(floor(turn),7.0);
    float vigor=fract(seed*13.31+sector*(0.406+seed*0.147));
    float offset=fract(turn)-0.5+0.21*(vigor-0.5);
    float ridge=1.0-smoothstep(0.0,0.26+0.094*vigor,abs(offset));
    return vec3(offset,vigor,ridge*ridge);
}

// Radius of the rounded section at the foot of the tree. The underlying
// soil top may be culled by the game, so cover the full square at grade.
float hnRootRadius(vec2 dir,vec3 lobe,float seed) {
    float major=max(abs(dir.x),abs(dir.y));
    float variation=0.024*dot(dir,vec2(cos(6.283*seed),sin(6.283*seed)));
    float rib=(0.103+0.131*lobe.y)*lobe.z;
    return max(0.5/major+0.042,0.627+variation+rib);
}

// The raised bark and the finer, forked soil trace share one endpoint.
// Leave at least 0.15 blocks of margin inside the second ring of soil.
float hnRootTip(float vigor) {
    return 1.72+0.61*vigor;
}

#ifdef HN_GROUND_VERTEX
float hnRootFreedom(ivec3 cell,vec2 p) {
    // Constrain the whole rim of a shared face. Independent seeds on
    // neighboring logs must never pull a common vertex apart.
    ivec3 dx=ivec3(int(sign(p.x)),0,0),dz=ivec3(0,0,int(sign(p.y)));
    vec2 pin=smoothstep(vec2(0.29),vec2(0.495),abs(p));
    float freedom=1.0;
    if(pin.x>0.0 && hnUprightBark(hnSoilID(cell+dx))) freedom*=1.0-pin.x;
    if(pin.y>0.0 && hnUprightBark(hnSoilID(cell+dz))) freedom*=1.0-pin.y;
    if(pin.x*pin.y>0.0 && hnUprightBark(hnSoilID(cell+dx+dz))) freedom*=1.0-pin.x*pin.y;
    return freedom;
}

// Add after the tessellated rounded box. toCenter is measured on the
// original square face, identical at duplicate triangle and block vertices.
vec3 hnRootOffset(vec3 relative,vec3 toCenter) {
    float h=clamp(0.5-toCenter.y,0.0,1.0);
    if(h>=0.997 || dot(toCenter.xz,toCenter.xz)<0.00001) return vec3(0.0);
    ivec3 cell=ivec3(floor(relative+fract(cameraPosition)+toCenter))+hnSoilOrigin;
    float fade=hnSoilFade(cell,relative);
    if(fade<=0.0 || !hnGroundedLog(cell,hnSoilID(cell-hnSoilUp))) return vec3(0.0);
    float freedom=hnRootFreedom(cell,-toCenter.xz);
    if(freedom<=0.0) return vec3(0.0);
    vec2 dir=normalize(-toCenter.xz);
    float seed=hnRootSeed(cell);
    vec3 lobe=hnRootLobe(dir,seed);
    float major=max(abs(dir.x),abs(dir.y));
    float projection=0.20*(abs(dir.x)+abs(dir.y));
    float section=major>0.928477 ? 0.5/major : projection+sqrt(projection*projection+0.01);
    float extent=hnRootRadius(dir,lobe,seed)-section;
    // Hold the flared rim nearly vertical through the ground intersection.
    // The roots die out with zero slope at the first unmodified log.
    float taper=(1.0-smoothstep(0.035,0.997,h))/(1.0+max(h-0.025,0.0)*(3.9-1.7*lobe.z));
    vec2 outwards=dir*extent*taper;
    return vec3(outwards.x,-0.038*(1.0-smoothstep(0.0,0.27,h)),outwards.y)*freedom*fade;
}

// Four-corner fallback when the terrain mesh is not subdivided.
vec3 hnRootFlare(vec3 relative,vec3 toCenter) {
    if(toCenter.y<0.48) return vec3(0.0);
    ivec3 cell=ivec3(floor(relative+fract(cameraPosition)+toCenter))+hnSoilOrigin;
    float fade=hnSoilFade(cell,relative);
    if(fade<=0.0 || !hnGroundedLog(cell,hnSoilID(cell-hnSoilUp))) return vec3(0.0);
    vec2 dir=-sign(toCenter.xz);
    float seed=hnRootSeed(cell);
    float amount=0.09+0.077*hnRootLobe(normalize(dir),seed).y;
    return vec3(amount*dir.x,-0.034,amount*dir.y)*hnRootFreedom(cell,-toCenter.xz)*fade;
}
#endif
#if !defined HN_GROUND_VERTEX || defined HN_ROOT_MESH
vec3 hnTurfColor(uint bits) {
    vec3 rgb=vec3((uvec3(bits)>>uvec3(8u,16u,0u))&uvec3(255u))/255.0;
    if(max(rgb.r,rgb.g)-rgb.b<0.045) rgb=vec3(0.52,0.71,0.29);
    // Match the grey tile and the olive bias applied by hnSurfaceDetail.
    vec3 turf=max(hnLinear(rgb)*vec3(0.43,0.255,0.31),vec3(0.025,0.032,0.016));
    return mix(turf,vec3(hnLuma(turf)),0.11);
}

#endif
#ifndef HN_GROUND_VERTEX
// Project little groups of standing grass onto the low bark. Derive the
// trunk cell from undeformed local coordinates, even for overhanging ribs.
void hnRootFringe(int id,vec3 relative,vec3 localPos,vec3 face,float pixel,inout vec3 base,inout vec3 n) {
    if(!hnUprightBark(id) || abs(face.y)>0.7 || localPos.y>0.28 || pixel>0.035) return;
    vec3 point=relative+fract(cameraPosition);
    ivec3 cell=ivec3(floor(point-localPos+0.5))+hnSoilOrigin;
    float fade=hnSoilFade(cell,relative)*(1.0-smoothstep(0.010,0.035,pixel));
    if(fade<=0.0 || !hnGroundedLog(cell,hnSoilID(cell-hnSoilUp))) return;
    #if HN_LABPBR == 1 && HN_DEPTH_MODE == 2
        if((texelFetch(hnSoilMap,cell,0).r&64u)!=0u) return;
    #endif
    vec2 p=point.xz-vec2(cell.xz-hnSoilOrigin.xz)-0.5;
    float h=point.y-float(cell.y-hnSoilOrigin.y);
    if(h>0.25 || dot(p,p)<0.05) return;
    vec2 dir=normalize(p);
    vec2 axis=abs(dir.x)>abs(dir.y) ? vec2(sign(dir.x),0.0) : vec2(0.0,sign(dir.y));
    ivec3 nearCell=cell+ivec3(int(axis.x),-1,int(axis.y));
    uint bits=texelFetch(hnSoilMap,nearCell,0).r;
    float seed=hnRootSeed(cell);
    vec3 lobe=hnRootLobe(dir,seed);
    float turn=atan(dir.y,dir.x)*0.159154943+seed;
    float moss=hnNoise(dir*10.0+vec2(13.0*h,seed*17.0));
    float grit=hnNoise(dir*57.0+vec2(43.0*h,seed*33.0));
    float damp=1.0-smoothstep(0.006,0.083+0.14*moss,h);
    base*=1.0-fade*damp*(0.59-0.13*lobe.z);
    if(int(bits>>24u)!=135) return;
    vec3 turf=hnTurfColor(bits);
    float skirt=0.012+0.063*moss*moss+0.025*(grit-0.5);
    float aa=max(0.001,0.87*pixel);
    base=mix(base,turf*(0.32+0.66*grit),fade*(1.0-smoothstep(skirt-aa,skirt+aa,h)));
    #if HN_DEPTH_MODE == 2
        // Up close the silhouette belongs to the bent blade mesh.
        fade*=smoothstep(5.0,7.8,length(relative));
        if(fade<=0.0) return;
    #endif
    for(int j=0;j<2;++j) {
        float count=j==0 ? 107.0 : 163.0;
        float s=count*(turn+h*(0.15*(moss-0.5)+(j==0 ? -0.056 : 0.084)));
        float slot=mod(floor(s),count);
        float luck=hnHash(vec2(slot,19.7*seed+count));
        float lengthBlade=0.033+moss*(0.034+0.15*luck);
        float t=clamp(h/lengthBlade,0.0,1.0);
        float side=(fract(s)-0.5+0.34*(luck-0.5))*4.15/count;
        float wide=(0.0037+0.0038*luck)*(1.0-t*t);
        float blade=fade*(1.0-smoothstep(0.77,1.0,t))*smoothstep(0.18,0.72,moss+0.25*luck);
        base*=1.0-0.54*blade*(1.0-smoothstep(0.0,wide+0.007+aa,abs(side-0.005)));
        blade*=1.0-smoothstep(wide-aa,wide+aa,abs(side));
        base=mix(base,turf*(0.40+0.54*t+0.43*luck),blade);
        n.xz+=blade*vec2(-dir.y,dir.x)*clamp(27.0*side,-0.18,0.18);
    }
    n=normalize(n);
}

// Search only cells within the longest root. Shade the closest trunk once,
// using its actual center across soil block boundaries.
void hnRootSoil(ivec3 cell,vec2 p,vec2 world,float aa,float fade,inout vec3 base,inout vec3 n) {
    vec2 fromLog=vec2(0.0);
    ivec3 tree=cell;
    float closest=hnRootTip(1.0)*hnRootTip(1.0);
    for(int i=0;i<25;++i) {
        ivec3 offset=ivec3(i%5-2,1,i/5-2);
        vec2 q=p-vec2(offset.xz);
        float d2=dot(q,q);
        if(d2>=closest || d2<0.16) continue;
        ivec3 testCell=cell+offset;
        uint owner=texelFetch(hnSoilMap,testCell,0).r;
        if(!hnUprightBark(int(owner>>24u))) continue;
        #if HN_LABPBR == 1 && HN_DEPTH_MODE == 2
            if((owner&64u)!=0u) continue;
        #endif
        if(!hnGroundedLog(testCell,hnSoilID(testCell-hnSoilUp))) continue;
        if(max(abs(offset.x),abs(offset.z))==2) {
            // Don't paint a detached tip beyond a gap, ledge or wall.
            ivec3 mid=cell+ivec3(floor(vec3(p.x,0.0,p.y)-0.5*vec3(q.x,0.0,q.y)+0.5));
            if(!hnRootBed(hnSoilID(mid)) || hnSoilID(mid+hnSoilUp)!=0) continue;
        }
        closest=d2;
        tree=testCell;
        fromLog=q;
    }
    if(tree.y==cell.y) return;
    float radius=sqrt(closest);
    vec2 dir=fromLog/radius;
    vec2 tangent=vec2(-dir.y,dir.x);
    float seed=hnRootSeed(tree);
    vec3 lobe=hnRootLobe(dir,seed);
    float foot=hnRootRadius(dir,lobe,seed);
    float chip=hnNoise(world*11.5);
    float thatch=hnNoise(mat2(0.6,0.8,-0.8,0.6)*world*48.5);
    float reach=radius-foot+0.092*(chip-0.5)+0.057*(thatch-0.5);
    float collar=fade*(1.0-smoothstep(-0.046,0.23,reach));
    vec3 loam=mix(base*0.50,vec3(0.074,0.039,0.019)*(0.25+1.31*thatch),0.73);
    base=mix(base,loam,collar);
    float t=clamp((radius-0.645)/(hnRootTip(lobe.y)-0.645),0.0,1.0);
    float twist=hnNoise(vec2(radius*6.7,seed*57.4+lobe.y*5.0))-0.5;
    float q=lobe.x*radius*0.91+(0.07+0.13*t)*twist+0.040*(chip-0.5)+0.012*(thatch-0.5);
    float width=(0.082+0.077*lobe.y)*(1.0-t)*(1.0-0.55*t)+0.011;
    float fork=q+(lobe.y<0.53 ? -1.0 : 1.0)*(0.27+0.22*seed)*max(0.0,t-0.29-0.19*lobe.y);
    float edge=min(abs(q)-width,abs(fork)-width*0.41);
    float bank=fade*(1.0-smoothstep(0.71,1.0,t))*(1.0-smoothstep(0.275,0.39,abs(lobe.x)));
    float root=bank*(1.0-smoothstep(-aa,aa,edge))*
               (1.0-smoothstep(0.61,0.94,thatch+0.32*t-0.25*chip));
    base*=1.0-0.50*bank*(1.0-smoothstep(-aa,0.025+aa,edge));
    if(root>0.0) {
        float lateral=abs(fork)<abs(q) ? fork : q;
        float flute=hnNoise(vec2(lateral*143.0,radius*13.0+seed));
        float grain=hnNoise(vec2(lateral*95.0+2.1*flute,radius*71.0));
        float crown=1.0-smoothstep(0.0,width,abs(lateral));
        float rib=0.41+0.49*crown+0.73*(flute-0.5)+0.24*thatch+0.53*(grain-0.5);
        base=mix(base,vec3(0.093,0.052,0.027)*max(0.09,rib),root);
        n.xz+=root*tangent*(0.46*clamp(lateral/width,-1.0,1.0)+0.23*(flute-0.5));
    }
    base*=1.0-0.58*fade*(1.0-smoothstep(-0.056,0.12,reach));
    n.xz+=0.11*dir*collar;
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
    if(hnRootBed(id)) hnRootSoil(cell,p,world,aa,fade,base,n);
    if(id==136) { n=normalize(n); return; }
    for(int k=0;k<2;++k) {
        vec2 axis=k==0 ? vec2(1,0) : vec2(0,1);
        vec2 tangent=axis.yx;
        float across=dot(axis,p);
        axis*=across<0.0 ? -1.0 : 1.0;
        float d=0.5-abs(across);
        if(d>=0.31) continue;
        ivec3 next=cell+ivec3(int(axis.x),0,int(axis.y));
        uint bits=texelFetch(hnSoilMap,next,0).r;
        int neighbor=int(bits>>24u);
        if(!hnRootBed(id) && neighbor!=135) continue;
        int above=hnSoilID(next+hnSoilUp);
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
