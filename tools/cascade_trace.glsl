// Standalone transport experiment. Distances are measured in cells.
// The host sets N to the side of a square power-of-two slice.
layout(local_size_x=64) in;
layout(binding=0) uniform sampler2D cells;
layout(binding=1) uniform sampler2D bounced;
uniform bool secondary;
layout(std430,binding=1) readonly buffer Previous { float prev[]; };
layout(std430,binding=2) writeonly buffer Next { float dst[]; };
uniform int span;
uniform int angles;
const float turn=6.283185307179586;

bool inside(ivec2 p) {
    return all(greaterThanEqual(p,ivec2(0))) && all(lessThan(p,ivec2(N)));
}
int cellIndex(ivec2 p) {
    return p.x+N*p.y;
}
ivec2 coordinate(int flatID) {
    return ivec2(flatID%N,flatID/N);
}

// The open boundary has zero incoming radiance. Walls and luminaires
// both terminate a ray. Ties at a grid vertex advance in both axes.
vec2 trace(vec2 origin,vec2 displacement) {
    ivec2 p=ivec2(floor(origin));
    ivec2 stepDir=ivec2(sign(displacement));
    vec2 interval=1.0/max(abs(displacement),vec2(1e-8));
    vec2 fraction=fract(origin);
    vec2 boundary=mix(fraction,1.0-fraction,greaterThan(stepDir,ivec2(0)));
    vec2 at=mix(vec2(1e8),boundary*interval,notEqual(stepDir,ivec2(0)));
    for (int i=0;i<=2*N;i++) {
        if (!inside(p)) return vec2(0.0);
        float v=texelFetch(cells,p,0).r;
        if (v!=0.0) {
            if (!secondary) return vec2(max(v,0.0),0.0);
            if (v>0.0) return vec2(0.0);
            // The last entry boundary selects a distinct side of the wall.
            // A lit wall never re-emits through the opposite face.
            vec2 entered=mix(vec2(-1e8),at-interval,notEqual(stepDir,ivec2(0)));
            vec4 rgbFaces=texelFetch(bounced,p,0);
            int xFace=int(stepDir.x>0), yFace=2+int(stepDir.y>0);
            if (abs(entered.x-entered.y)<1e-6) {
                // At an exact vertex, prefer the face open to air. For a
                // corner with two visible sides share the incoming weight.
                ivec2 a=p-ivec2(stepDir.x,0), b=p-ivec2(0,stepDir.y);
                bool westEast=inside(a) && texelFetch(cells,a,0).r==0.0;
                bool northSouth=inside(b) && texelFetch(cells,b,0).r==0.0;
                if (westEast==northSouth) return vec2(0.5*(rgbFaces[xFace]+rgbFaces[yFace]),0.0);
                return vec2(rgbFaces[westEast ? xFace : yFace],0.0);
            }
            return vec2(rgbFaces[entered.x>entered.y ? xFace : yFace],0.0);
        }
        float hit=min(at.x,at.y);
        if (hit>=1.0) break;
        bvec2 mask=lessThanEqual(at,vec2(hit+1e-7));
        p+=ivec2(mask)*stepDir;
        at+=mix(vec2(0),interval,mask);
    }
    return vec2(0.0,1.0);
}
vec2 heading(int i,int count) {
    float alpha=turn*(float(i)+0.5)/float(count);
    return vec2(cos(alpha),sin(alpha));
}
