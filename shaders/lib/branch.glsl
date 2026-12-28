// Three tapered triangular tubes use 24 output vertices. Only the triangle
// containing the socket emits them. No branches on posts facing open air.
void hnBough(vec3 p,vec3 q,float radius,float endRadius,vec3 bark,float age) {
    vec3 axis=normalize(q-p);
    vec3 x=normalize(cross(axis,abs(axis.y)<0.86 ? vec3(0,1,0) : vec3(1,0,0)));
    vec3 y=cross(x,axis);
    for(int j=0;j<=3;j++) {
        float a=2.0943951*float(j);
        vec3 n=x*cos(a)+y*sin(a);
        hnGrow(197,p+radius*n,n,bark,vec3(float(j),age,0.0));
        hnGrow(197,q+endRadius*n,n,bark,vec3(float(j),age+0.5,0.0));
    }
    EndPrimitive();
}

bool hnBranch() {
    vec3 face=hnPatch_faceNormal[0];
    if(face.y< -0.5 || dot(hnPatch_meshNormal[0],hnPatch_meshNormal[0])<0.25 ||
       dot(hnPatch_relativePos[0],hnPatch_relativePos[0])>144.0) return false;
    vec3 a=hnPatch_relativePos[0]-hnPatch_meshOffset[0];
    vec3 b=hnPatch_relativePos[1]-hnPatch_meshOffset[1];
    vec3 c=hnPatch_relativePos[2]-hnPatch_meshOffset[2];
    vec3 origin=floor((a+b+c)/3.0+fract(cameraPosition)-face*0.18);
    ivec3 cell=ivec3(origin)+hnSoilOrigin;
    vec3 center=origin+0.5-fract(cameraPosition);
    if(hnSoilFade(cell,center)<=0.0) return false;
    ivec3 neighbor=cell+ivec3(round(face));
    if(texelFetch(hnSoilMap,neighbor,0).r!=0x00800000u) return false;

    vec3 u=abs(face.y)>0.5 ? vec3(1,0,0) : vec3(face.z,0,-face.x);
    vec3 v=cross(face,u);
    float seed=hnHash(vec2(hnRootSeed(cell)*78.2+dot(face,vec3(1,3,5)),
                            mod(origin.y+floor(cameraPosition.y),512.0)));
    float s=fract(37.07*seed);
    vec3 socket=center+0.5*face+u*(0.41*seed-0.19)+v*(0.19*s-0.187);
    mat2 tri=mat2(dot(b-a,u),dot(b-a,v),dot(c-a,u),dot(c-a,v));
    if(abs(determinant(tri))<1.e-7) return false;
    vec2 w=inverse(tri)*vec2(dot(socket-a,u),dot(socket-a,v));
    if(min(w.x,w.y)<0.0 || w.x+w.y>1.0) return false;
    float fade=1.0-smoothstep(7.0,11.0,length(socket));
    if(fade<=0.003) return false;
    // The socket stays in bark, while the split carries a small part of
    // the downwind flex at the tips. Both ends remain in this leaf cell.
    float flex=sin(frameTimeCounter*0.001745329252*955.0+seed*6.28);
    vec2 drift=hnWind(frameTimeCounter)*((0.026+0.023*flex)*(1.0+rainStrength));
    vec3 shift=vec3(drift.x,0.0,drift.y);
    vec3 fork=socket+0.43*face+v*(0.06+0.09*seed)+u*(0.17*s-0.08)+0.23*shift;
    vec3 tip=center+1.36*face+v*(0.23+0.12*s)+u*(0.23-0.4*seed)+shift;
    vec3 bud=center+1.17*face+v*(0.10-0.28*s)+u*(seed<0.5 ? -0.32 : 0.32)+shift;
    vec3 bark=vec3(0.113,0.058,0.025)*(0.74+0.44*s);
    hnBough(socket-0.13*face,fork,0.115*fade,0.062*fade,bark,0.0);
    hnBough(fork-0.035*face,tip,0.057*fade,0.012*fade,bark,0.5);
    hnBough(fork-0.044*face,bud,0.039*fade,0.008*fade,bark,0.5);
    return true;
}
