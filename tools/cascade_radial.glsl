// Position is decimated by two along both axes, direction multiplied
// by four. Each level stores the same number of scalar lanes.
uniform float nearRadius;
uniform float farRadius;
uniform int last;
float childMean(ivec2 probe,int lane) {
    int width=N/(2*span);
    ivec2 q=clamp(probe,ivec2(0),ivec2(width-1));
    int base=((q.x+width*q.y)*angles+lane)*4;
    return 0.25*(prev[base]+prev[base+1]+prev[base+2]+prev[base+3]);
}
void main() {
    int idx=int(gl_GlobalInvocationID.x);
    if (span==0) {
        float sum=0.0;
        for (int k=0;k<angles;k++) sum+=prev[angles*idx+k];
        dst[idx]=sum/float(angles);
        return;
    }
    int width=N/span;
    int lane=idx%angles;
    int probe=idx/angles;
    ivec2 pos=ivec2(probe%width,probe/width);
    vec2 origin=vec2(pos*span)+0.5;
    vec2 dir=heading(lane,angles);
    vec2 segment=trace(origin+nearRadius*dir,(farRadius-nearRadius)*dir);
    float farField=0.0;
    if (last==0 && segment.y>0.0) {
        ivec2 q=pos/2;
        vec2 f=fract(vec2(pos)*0.5);
        float a=mix(childMean(q,lane),childMean(q+ivec2(1,0),lane),f.x);
        float b=mix(childMean(q+ivec2(0,1),lane),childMean(q+ivec2(1),lane),f.x);
        farField=mix(a,b,f.y);
    }
    dst[idx]=segment.x+segment.y*farField;
}
