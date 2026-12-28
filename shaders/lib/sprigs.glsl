// All tests run on an undeformed 16-texel sprite. The shadow and terrain
// cards have the same coordinates, including both halves of tall plants.
// The first component is a signed margin. The others describe the fold,
// pigment gain and inclination of the foremost visible blade.
float hnSprigHash(vec2 cell) {
    vec3 q=fract(cell.xyx*vec3(0.123,0.209,0.317));
    q+=dot(q,q.yzx+17.73);
    return fract(q.x*(q.y+q.z));
}

vec4 hnSward(vec2 p,float seed,float wind) {
    vec4 blade=vec4(-1.0,0.0,1.0,0.0);
    float h=p.y;
    // Warp two fans of contiguous lanes. Each lane owns a single blade,
    // with the same root, tilt, hue and maximum height along its length.
    for(int j=0;j<2;j++) {
        float f=float(j);
        float x=(p.x-0.5)/(0.54+0.80*h-0.19*h*h);
        float lane=x*(17.0+3.0*f)+seed*31.0+f*2.78
                  +h*h*(1.4*sin(8.4*x+5.1*seed+f*3.1)+wind*0.88);
        float r=hnSprigHash(vec2(floor(lane),seed+f));
        float peak=(0.49+0.48*r)*(1.0-1.71*x*x)-0.13*f;
        float t=h/max(peak,0.03);
        float u=fract(lane)-0.5+(r-0.5)*0.23;
        float width=(0.29+0.079*r)*max(0.0,1.0-t*t);
        float margin=min(min(width-abs(u),1.0-t),0.46-abs(x));
        if(margin<=0.0 && margin<=blade.x) continue;
        float fold=clamp(u/max(width,0.035),-1.0,1.0);
        float rib=1.0-smoothstep(0.025,0.19,abs(fold));
        blade=vec4(margin,0.48*fold+0.21*(r-0.5),
                   0.61+0.31*r+0.30*min(t,1.0)+0.11*rib-0.10*fold-0.064*f,
                   0.26+0.28*h+0.17*r);
    }
    return blade;
}

vec4 hnFern(vec2 p,float seed,float wind,bool tall) {
    vec4 leaf=vec4(-1.0,0.0,1.0,0.0);
    vec2 d=p-vec2(0.5,0.0);
    // A fan of arching fronds, with alternating pairs of leaflets attached
    // to the rachis. Shift each tip while keeping the root at the same point.
    for(int j=0;j<7;j++) {
        float f=float(j-3);
        float r=fract(0.618034*f+seed*7.32);
        vec2 axis=vec2(0.135*f+0.052*(r-0.5),0.87-0.058*f*f+0.13*(r-0.5));
        float len=length(axis);
        axis/=len;
        float t=dot(d,axis)/len;
        if(t<0.0 || t>1.0) continue;
        float u=dot(d,vec2(axis.y,-axis.x))+t*(1.0-t)*0.058*f+0.024*t*d.y*wind;
        float span=0.015+0.104*4.0*t*(1.0-t);
        if(abs(u)>span) continue;
        float side=abs(u)/span;
        float row=(t-0.47*abs(u))*(tall ? 15.0 : 10.0)+0.19*sign(u)+r;
        float pinna=fract(row)-0.5;
        float rachis=(0.0085-0.005*t-abs(u))*18.0;
        float edge=min(0.33*(1.0-side*side)-abs(pinna),min(1.0-side,t-0.09));
        float margin=max(rachis,edge);
        if(margin<=0.0 && margin<=leaf.x) continue;
        float rib=1.0-smoothstep(0.01,0.105,abs(pinna));
        leaf=vec4(margin,sign(u)*0.32*side+0.52*pinna,
                  0.68+0.17*r+0.20*t+0.11*side+0.105*rib+0.13*step(0.0,rachis),
                  0.33+0.43*side+0.20*pinna);
    }
    return leaf;
}

vec4 hnLeafSpray(vec2 p,float seed,float phase,float pressure,int id) {
    vec4 leaf=vec4(-1.0,0.0,1.0,0.0);
    bool spruce=id==118;
    // The two layers have different orientations and periods. Each leaf
    // pivots around its petiole with an independent, clock-periodic flutter.
    for(int j=0;j<2;j++) {
        float f=float(j);
        vec2 q=p-0.5;
        q=j==0 ? mat2(0.84,0.54,-0.54,0.84)*q : mat2(0.60,-0.80,0.80,0.60)*q;
        vec2 scale=spruce ? vec2(3.8,3.6) : (id==119 ? vec2(4.7,3.8) : vec2(6.3,4.3));
        q=q*scale*(1.0+0.22*f);
        q+=seed*vec2(5.31,7.73)+0.15*sin(q.yx*2.29+seed);
        q.x+=floor(q.y)*0.47;
        float r=hnSprigHash(floor(q)+seed);
        vec2 uv=fract(q);
        float t=uv.y;
        float flutter=sin(phase*2181.0+6.283*r+sin(phase*955.0+seed*5.2));
        float u=uv.x-0.50+(0.74*(r-0.5)+pressure*flutter)*(t-0.37);
        float span=4.0*t*(1.0-t);
        float w=(0.31+0.14*r)*span;
        if(id==119) w*=1.0+0.075*sin(24.0*t);
        float edge=w-abs(u);
        float ridge=1.0-smoothstep(0.009,0.057,abs(u));
        if(spruce) {
            float pin=fract(9.0*(t-0.50*abs(u))+0.17*sign(u))-0.5;
            edge=min(0.43*(1.0-0.87*t)-abs(u),0.35-abs(pin));
            ridge=1.0-smoothstep(0.00,0.135,abs(pin));
        }
        float stalk=0.019-0.013*t-abs(u);
        float margin=max(stalk,edge);
        if(margin<=0.0 && margin<=leaf.x) continue;
        float fold=clamp(u*5.2,-1.0,1.0);
        float rib=abs(fract(5.3*t-2.2*abs(u)+0.5)-0.5);
        float veins=spruce ? 0.0 : 1.0-smoothstep(0.01,0.16,rib);
        leaf=vec4(margin,0.42*fold+pressure*flutter,
                  0.67+0.23*r+0.16*t+0.092*ridge+0.046*veins+0.075*f-0.079*fold,
                  0.42*(t-0.37)+0.21*(r-0.5));
    }
    return leaf;
}

vec3 hnSprigNormal=vec3(0.0);
vec4 hnSprig(int id,vec2 uv,vec2 mid,vec2 halfTile,vec3 rel,vec3 local,vec4 source) {
    bool canopy=hnCanopy(id);
    bool fern=id==196 || id==192 || id==193;
    if(!(canopy || fern || id==105 || id==194 || id==195 || id==132)) return source;
    float dist=length(rel);
    if(dist>=12.0) return source;
    if(source.a>0.001 && source.a<0.999) return source;
    vec2 size=vec2(textureSize(gtexture,0));
    if(any(greaterThan(abs(halfTile*size-8.0),vec2(0.22)))) return source;
    ivec2 lo=ivec2(round((mid-halfTile)*size));
    if(any(lessThan(lo,ivec2(0))) || any(greaterThan(lo+16,ivec2(size)))) return source;
    vec2 st=vec2(0.5)+0.5*(uv-mid)/vec2(halfTile.x,-halfTile.y);
    bool tall=id>=192 && id<=195;
    float upper=(id==193 || id==195) ? 1.0 : 0.0;
    if(tall) st.y=(st.y+upper)*0.5;
    vec3 cell=floor(rel+fract(cameraPosition)-local+0.5);
    cell.y-=upper;
    vec3 tile=mod(mod(floor(cameraPosition),1024.0)+cell,1024.0);
    float seed=hnSprigHash(tile.xz+tile.y*vec2(0.72,0.31));
    float phase=frameTimeCounter*0.001745329252;
    float pressure=0.045+0.081*rainStrength;
    float breeze=sin(phase*1381.0+seed*6.28)*(0.28+0.54*rainStrength);
    vec4 shape;
    if(canopy || id==132) shape=hnLeafSpray(st,seed,phase,pressure,id);
    else if(fern) shape=hnFern(st,seed,breeze,tall);
    else shape=hnSward(st,seed,breeze);

    float nearField=1.0-smoothstep(6.0,12.0,dist);
    if(id==132 && source.a<0.5) return source;
    float contour=mix(source.a-0.5,clamp(3.5*shape.x,-0.5,0.5),nearField);
    // Recover only pigment from this sprite. Keep transparent padding,
    // fractional-alpha artwork and the neighboring atlas tiles out.
    vec4 a=texelFetch(gtexture,lo+ivec2(7,12),0);
    vec4 b=texelFetch(gtexture,lo+ivec2(8,10),0);
    vec4 c=texelFetch(gtexture,lo+ivec2(6,8),0);
    vec4 d=texelFetch(gtexture,lo+ivec2(10,6),0);
    vec4 alpha=vec4(a.a,b.a,c.a,d.a);
    float count=dot(alpha,vec4(1.0));
    if(count<0.5 || any(greaterThan(min(alpha,1.0-alpha),vec4(0.001)))) return source;
    if(contour<0.0) return vec4(0.0);
    vec3 pigment=(a.rgb*a.a+b.rgb*b.a+c.rgb*c.a+d.rgb*d.a)/count;
    if(source.a>0.99) pigment=mix(pigment,source.rgb,canopy ? 0.34 : 0.18);
    hnSprigNormal=vec3(shape.y,shape.w,nearField);
    vec3 color=clamp(pigment*shape.z,0.0,1.0);
    return vec4(source.a>0.99 ? mix(source.rgb,color,nearField) : color,1.0);
}

void hnSprigSurface(vec3 face,vec3 local,int kind,inout vec3 n,inout float ao,
                    inout float transmission) {
    vec3 x=abs(face.y)>0.9 ? vec3(1,0,0) : normalize(vec3(face.z,0,-face.x));
    vec3 y=cross(face,x);
    vec3 tilt=hnSprigNormal.x*x+hnSprigNormal.y*y;
    n=normalize(mix(n,normalize(face+tilt),hnSprigNormal.z));
    bool tall=kind>=192 && kind<=195;
    float h=(local.y+(kind==193 || kind==195 ? 1.0 : 0.0))*(tall ? 0.5 : 1.0);
    if(!hnCanopy(kind) && kind!=132)
        ao*=mix(0.79,1.0,smoothstep(0.0,0.49,h));
    transmission=max(transmission,0.13+0.15*abs(hnSprigNormal.x));
}
