const ivec2 axis[4]=ivec2[4](ivec2(1,0),ivec2(-1,0),ivec2(0,1),ivec2(0,-1));
#ifdef BOUNCE
// A common reference wall field isolates transport from source-generation error.
void main() {
    int idx=int(gl_GlobalInvocationID.x);
    ivec2 p=coordinate(idx);
    float wall=texelFetch(cells,p,0).r;
    for (int side=0;side<4;side++) {
        ivec2 q=p+axis[side];
        float flux=0.0;
        if (wall<0.0 && inside(q) && texelFetch(cells,q,0).r==0.0) {
            vec2 n=vec2(axis[side]);
            vec2 start=vec2(p)+0.5+n*0.5001;
            for (int i=0;i<angles;i++) {
                vec2 d=heading(i,angles);
                if (dot(d,n)>0.0) flux+=trace(start,d*float(2*N)).x*dot(d,n);
            }
        }
        dst[4*idx+side]=0.42*flux*(turn*0.5/float(angles));
    }
}
#elif defined REFERENCE
void main() {
    int idx=int(gl_GlobalInvocationID.x);
    vec2 p=vec2(coordinate(idx))+0.5;
    float sum=0.0;
    for (int i=0;i<angles;i++) {
        sum+=trace(p,heading(i,angles)*float(2*N)).x;
    }
    dst[idx]=sum/float(angles);
}
#else
// Isotropic four-neighbour propagation inspired by the six-face volume.
// Re-inject stable emitters and prevent transfer through solids.
void main() {
    int idx=int(gl_GlobalInvocationID.x);
    ivec2 p=coordinate(idx);
    float value=texelFetch(cells,p,0).r;
    if (value!=0.0 || span==0) {
        dst[idx]=secondary ? 0.0 : max(value,0.0);
        return;
    }
    float total=0.0, peak=0.0;
    for (int i=0;i<4;i++) {
        ivec2 q=p+axis[i];
        if (!inside(q)) continue;
        float incident=prev[cellIndex(q)];
        if (secondary && texelFetch(cells,q,0).r<0.0)
            incident=texelFetch(bounced,q,0)[i^1];
        total+=incident;
        peak=max(peak,incident);
    }
    dst[idx]=0.77*mix(peak,0.25*total,0.51);
}
#endif
