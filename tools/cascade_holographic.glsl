// Split the circle into four equal views. A column stores all transverse
// positions, even as the longitudinal spacing doubles at each level.
// At span S, lane j covers slopes [2*j/S-1,2*(j+1)/S-1].
layout(std430,binding=3) buffer Intervals { vec2 edge[]; };
uniform int levelStart;
uniform int adjacentStart;
uniform int stage;
uniform int directLength;

ivec2 orient(ivec2 p,int q) {
    if (q==0) return p;
    if (q==1) return ivec2(N-1-p.y,p.x);
    if (q==2) return ivec2(N-1)-p;
    return ivec2(p.y,N-1-p.x);
}
int edgeIndex(int base, int s, int q, ivec2 probe, int d) {
    int column=probe.x/s+(N/s)*q;
    return base+(column*N+probe.y)*(s+1)+d;
}
int coneIndex(int s,int q,ivec2 probe,int d) {
    return q*N*N+probe.x*N+probe.y*s+d;
}
vec2 chain(int q,ivec2 probe,int a,int b) {
    int h=span/2;
    vec2 first=edge[edgeIndex(adjacentStart,h,q,probe,a)];
    ivec2 mid=probe+ivec2(h,2*a-h);
    if (!inside(mid)) return vec2(first.x,0.0);
    vec2 second=edge[edgeIndex(adjacentStart,h,q,mid,b)];
    return vec2(first.x+first.y*second.x,first.y*second.y);
}

void upward(int idx) {
    int d=idx%(span+1);
    int column=idx/(span+1);
    int q=column/((N/span)*N);
    ivec2 probe=ivec2((column/N)%(N/span)*span,column%N);
    vec2 segment;
    if (span<=directLength) {
        ivec2 start=orient(probe,q);
        ivec2 end=orient(probe+ivec2(span,2*d-span),q);
        segment=trace(vec2(start)+0.5,vec2(end-start));
    } else {
        // An odd slope straddles two neighbouring directions. Both
        // Manhattan orderings have the same exact endpoint.
        int a=d/2, b=d-a;
        segment=chain(q,probe,a,b);
        if (a!=b) segment=0.5*(segment+chain(q,probe,b,a));
    }
    edge[levelStart+idx]=segment;
}

void downward(int idx) {
    int d=idx%span;
    int q=idx/(N*N);
    ivec2 probe=ivec2(((idx/N)/span)%(N/span)*span,(idx/span)%N);
    bool coincident=(probe.x/(2*span))*2*span==probe.x;
    int distanceStep=coincident ? 2*span : span;
    int start=coincident ? adjacentStart : levelStart;
    float total=0.0;
    for (int side=0;side<2;side++) {
        int child=2*d+side;
        int boundary=(d+side)*(distanceStep/span);
        ivec2 join=probe+ivec2(distanceStep,2*boundary-distanceStep);
        vec2 nearRay=edge[edgeIndex(start,distanceStep,q,probe,boundary)];
        float lo=float(child)/float(span)-1.0;
        float hi=float(child+1)/float(span)-1.0;
        float flux=nearRay.x*(atan(hi)-atan(lo))/turn;
        if (inside(join)) flux+=nearRay.y*prev[coneIndex(2*span,q,join,child)];
        if (coincident && 2*span<N) {
            float aligned=prev[coneIndex(2*span,q,probe,child)];
            flux=0.5*(flux+aligned);
        }
        total+=flux;
    }
    dst[idx]=total;
}

float gather(ivec2 pos) {
    float fluence=0.0;
    for (int q=0;q<4;q++) {
        ivec2 p=orient(pos,(4-q)%4);
        fluence+=prev[coneIndex(1,q,p,0)];
    }
    return fluence;
}
void main() {
    int idx=int(gl_GlobalInvocationID.x);
    if (stage==0) {
        upward(idx);
    } else if (stage==1) {
        downward(idx);
    } else {
        ivec2 p=coordinate(idx);
        float value=gather(p);
        // Weight only open neighbours. Averages across a wall would
        // erase the distinction between angular error and leakage.
        if (stage==3 && texelFetch(cells,p,0).r==0.0) {
            float sum=4.0*value, weight=4.0;
            for (int i=0;i<4;i++) {
                ivec2 offset=i<2 ? ivec2(i*2-1,0) : ivec2(0,i*2-5);
                ivec2 adjacent=p+offset;
                if (inside(adjacent) && texelFetch(cells,adjacent,0).r==0.0) {
                    sum+=gather(adjacent);
                    weight+=1.0;
                }
            }
            value=sum/weight;
        }
        dst[idx]=value;
    }
}
