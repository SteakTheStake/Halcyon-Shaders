// Flower spikes and racemes share one root in the moving card pair.
// Positions below are in block units, measured from that root. Stalks
// use rounded line segments. Petals and leaves use the same ray order.
struct HnCluster {
    vec3 p;
    vec3 eye;
    float fine;
    float depth;
    vec3 color;
    vec3 normal;
};

void hnPedicel(inout HnCluster c,vec3 from,vec3 to,float width,vec3 color) {
    vec3 axis=to-from;
    vec3 projected=axis-c.eye*dot(axis,c.eye);
    float f=clamp(dot(c.p-from,projected)/max(1.e-8,dot(projected,projected)),0.0,1.0);
    vec3 center=from+axis*f;
    vec3 hit;
    if(!hnFloretHit(c.p-center,c.eye,vec3(width*(1.1-0.23*f)),c.depth,hit)) return;
    c.normal=normalize(hit);
    hnPetalTransmission=0.12;
    c.color=color*(0.78+0.21*f+0.12*dot(c.eye,c.normal));
}

// Long axis points from the receptacle to the tip. Narrow ribs spread
// outwards with the blade and gently turn its normal in the same frame.
void hnLamina(inout HnCluster c,vec3 base,vec3 tip,vec3 across,float width,
              float thickness,vec3 heart,vec3 lip) {
    vec3 x=normalize(tip-base);
    vec3 z=normalize(cross(x,across));
    vec3 y=cross(z,x);
    mat3 frame=mat3(x,y,z);
    vec3 axes=vec3(0.53*length(tip-base),width,thickness);
    vec3 hit;
    if(!hnFloretHit(transpose(frame)*(c.p-0.5*(tip+base)),transpose(frame)*c.eye,axes,c.depth,hit)) return;
    float edge=abs(hit.y);
    hnPetalTransmission=0.27+0.13*hit.x+0.22*edge;
    float rib=c.fine*sin(14.0*edge-1.7*hit.x+1.0);
    float midrib=c.fine*(1.0-smoothstep(0.02,0.16,edge));
    vec3 normal=hit/axes;
    normal.y+=(0.17*hit.y+0.052*rib)/thickness;
    c.normal=normalize(frame*normal);
    c.color=mix(heart,lip,smoothstep(-0.97,0.9,hit.x))*(0.91+0.08*edge+0.11*midrib+0.052*rib);
}

vec4 hnClusterHead(int id,vec2 st,vec3 u,vec3 v,vec3 eye,float seed,float fine,vec4 sprite,inout vec3 n) {
    if(id<180 || id>183) return sprite;
    bool orchid=id==180,lily=id==181,fire=id==182;
    vec3 p=(st.x-0.5)*u+(st.y-1.0)*v;
    vec3 up=-normalize(v);
    // Bound the search without removing steeply tilted stems.
    vec3 axis=cross(eye,up);
    float across=dot(axis,p);
    if(across*across>0.115*dot(axis,axis)) return vec4(0.0);
    HnCluster c=HnCluster(p,eye,fine,-99.0,vec3(0),up);
    float phase=seed*6.2831853;
    vec3 side=normalize(cross(up,vec3(sin(phase),0,cos(phase))));
    vec3 front=cross(side,up);
    vec3 green=fire ? vec3(0.15,0.47,0.39) : vec3(0.31,0.54,0.14);
    if(id==183) green=vec3(0.19,0.205,0.115);
    float lengthScale=orchid ? 0.63 : (lily ? 0.69 : (fire ? 0.57 : 0.56));
    vec3 crown=up*lengthScale+side*(lily ? 0.115 : 0.036);
    float stalk=mix(0.018,0.011,fine);
    hnPedicel(c,vec3(0),crown,stalk,green);
    // Long basal leaves on lily and orchid. Torchflower and wither rose
    // carry alternating leaves higher up the stalk.
    for(int i=0;i<4;i++) {
        float f=float(i);
        float a=f*2.48;
        vec3 radial=side*cos(a)+front*sin(a);
        vec3 start=crown*((orchid || lily) ? 0.024 : 0.14+0.15*f);
        float height=lily ? 0.32+0.047*f : (orchid ? 0.17+0.039*f : 0.11+0.016*f);
        vec3 tip=start+up*height+radial*(0.255-0.025*f);
        hnLamina(c,start,tip,cross(radial,up),lily ? 0.075 : 0.044,0.014,
                  green*0.59,green*1.15);
    }
    if(lily) {
        // Five pendant bells attached by short arched stems.
        for(int i=0;i<5;i++) {
            float f=float(i),size=1.0-0.067*f;
            vec3 start=crown*(0.54+0.115*f);
            vec3 dir=normalize(side*(i%2==0 ? 1.0 : -0.72)+front*(0.57-0.18*f));
            vec3 bend=start+0.062*dir+0.036*up;
            vec3 base=bend+0.044*dir-0.024*up;
            hnPedicel(c,start,bend,0.007,green);
            hnPedicel(c,bend,base,0.006,green);
            vec3 tip=base+(dir*0.023-up*0.106)*size;
            hnLamina(c,base,tip,cross(dir,up),0.049*size,0.047*size,
                      vec3(0.61,0.74,0.39),vec3(1.0,0.99,0.945));
            for(int j=0;j<4;j++) {
                float a=1.5707963*float(j)+f;
                vec3 rim=side*cos(a)+front*sin(a);
                hnLamina(c,mix(base,tip,0.57),tip+rim*0.055*size,cross(rim,up),
                          0.031*size,0.014,vec3(0.88,0.915,0.77),vec3(1.0,1.0,0.988));
            }
        }
    } else if(orchid) {
        // Two lateral sprays and a terminal flower. A broad upper sepal
        // frames a lobed cobalt lip beneath a pale throat.
        for(int i=0;i<3;i++) {
            float a=float(i)*2.39996;
            vec3 dir=side*cos(a)+front*sin(a);
            vec3 stem=crown*(0.58+0.21*float(i));
            vec3 base=stem+dir*(i==2 ? 0.04 : 0.126)+up*0.065;
            hnPedicel(c,stem,base,0.008,green);
            vec3 wide=cross(dir,up);
            vec3 face=normalize(dir+0.49*up);
            vec3 vertical=cross(wide,face);
            for(int j=0;j<5;j++) {
                float theta=float(j)*1.256637;
                vec3 radial=wide*sin(theta)+vertical*cos(theta);
                vec3 tip=base+radial*(j==0 ? 0.115 : 0.098)+face*(j<2 ? 0.028 : 0.051);
                hnLamina(c,base,tip,cross(radial,face),0.044,0.014,
                          vec3(0.19,0.29,0.73),vec3(0.24,0.865,0.995));
            }
            hnLamina(c,base,base+0.103*face-0.047*vertical,wide,0.047,0.022,
                      vec3(0.97,0.945,0.61),vec3(0.145,0.45,0.91));
        }
    } else {
        // A tall, two-tone spike of bracts or a compact spiral of dark
        // velvet petals. Both turn inwards towards their growing center.
        for(int i=0;i<14;i++) {
            float f=float(i)/13.0;
            float a=2.399963*float(i);
            vec3 dir=side*cos(a)+front*sin(a);
            vec3 start=crown+up*(fire ? 0.152 : 0.041)*f;
            float rise=fire ? 0.104+0.108*f : 0.06+0.098*f;
            vec3 tip=start+dir*mix(fire ? 0.136 : 0.165,0.024,f)+up*rise;
            vec3 heart=fire ? vec3(0.65,0.095,0.095) : vec3(0.058,0.035,0.071);
            vec3 lip=fire ? mix(vec3(1,0.28,0.035),vec3(1,0.89,0.146),f)
                          : mix(vec3(0.115,0.117,0.16),vec3(0.34,0.158,0.29),f);
            hnLamina(c,start,tip,cross(dir,up),fire ? 0.042 : 0.058,
                      fire ? 0.02 : 0.027,heart,lip);
        }
    }
    if(c.depth< -90.0) return vec4(0.0);
    hnFlowerSurface=true;
    n=c.normal;
    return vec4(clamp(c.color,0.0,1.0),1.0);
}
