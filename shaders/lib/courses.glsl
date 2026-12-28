// Coordinates are in blocks in the original face plane. These functions
// also run in the tessellator and the relief ray, without a texture atlas.
const float hnCobbleDepth=0.083;
const float hnBoardDepth=0.036;

// Search one ring around a 4 by 4 lattice. Each center moves at most
// 0.29 cells per axis. Even the farthest point in the current cell is
// closer to its center than to any center outside the search window.
vec4 hnCobbleCourse(vec2 uv,out vec2 slope) {
    float wear=hnNoise(mat2(14,9,-9,14)*uv+3.41);
    vec2 p=uv*4.0+vec2(0.103,-0.079)*(wear-0.5);
    vec2 cell=floor(p), local=fract(p)-0.5;
    vec2 first=vec2(0), second=vec2(0), other=vec2(0);
    float best=8.0, next=8.0, third=8.0, seed=0.0;
    for(int i=0;i<9;++i) {
        vec2 offset=vec2(i%3-1,i/3-1);
        // One integer mix supplies two independent offsets and a stone tint.
        ivec2 c=ivec2(cell+offset);
        uint bits=uint(c.x)*0x27d4eb2du+uint(c.y)*0x9e3779b9u+0x3d6d79cbu;
        bits=(bits^(bits>>16u))*0x85ebca6bu;
        bits=(bits^(bits>>13u))*0xc2b2ae35u;
        bits^=bits>>16u;
        vec2 jitter=vec2(bits&1023u,(bits>>10u)&1023u)*(0.58/1023.0)-0.29;
        vec2 delta=local-offset-jitter;
        float d=dot(delta,delta);
        if(d<third) {
            other=d<next ? second : delta;
            third=max(next,d);
        }
        if(d<next) {
            bool nearer=d<best;
            second=nearer ? first : delta;
            next=nearer ? best : d;
            if(nearer) {
                best=d;
                first=delta;
                seed=float(bits>>20u)/4095.0;
            }
        }
    }
    // The squared-distance difference vanishes on the bisector.
    // Ease away triple junctions so the stones have broken rounded corners.
    // A polynomial smooth minimum gives a continuous bisector slope
    // when the second and third closest centers exchange places.
    float corner=max(0.0,1.0-(third-next)/0.47);
    float edge=(next-best-0.1175*corner*corner)*0.125-0.007*smoothstep(0.48,0.93,wear);
    second=mix(second,other,0.5*corner);
    float width=0.045+0.011*seed;
    float t=clamp((edge-0.003)/width,0.0,1.0);
    float shoulder=t*t*(3.0-2.0*t);
    float bed=0.145+0.066*(wear-0.5);
    float crown=0.813-0.32*best+0.19*(seed-0.5)+0.101*(wear-0.5);
    slope=((second-first)*((crown-bed)*6.0*t*(1.0-t)/width)
           -2.56*first*shoulder)*hnCobbleDepth;
    return vec4(edge,seed,wear,mix(bed,crown,shoulder));
}

// Four courses per block. The stagger puts the board ends and both long
// edges on the original 16-pixel grid, including across negative positions.
vec2 hnBoardCell(vec2 uv) {
    float row=floor(4.0*uv.y);
    return vec2(uv.x+0.5*mod(row,2.0),4.0*uv.y);
}

vec4 hnBoardCourse(vec2 uv,out vec2 slope) {
    vec2 p=hnBoardCell(uv);
    float seed=hnHash(floor(p)+vec2(41,7));
    vec2 local=(fract(p)-0.5)*vec2(1.0,0.25);
    vec2 inset=vec2(0.5,0.125)-abs(local);
    float edge=min(inset.x,inset.y);
    vec2 inward=-sign(local)*(inset.x<inset.y ? vec2(1,0) : vec2(0,1));
    float t=clamp((edge-0.003)/0.017,0.0,1.0);
    float shoulder=t*t*(3.0-2.0*t);
    float bow=local.y*8.0;
    float tilt=seed-0.5;
    float crown=0.715+0.19*tilt-0.086*bow*bow+0.09*tilt*bow;
    slope=(inward*((crown-0.13)*6.0*t*(1.0-t)/0.017)
           +vec2(0,8.0*(0.09*tilt-0.172*bow)*shoulder))*hnBoardDepth;
    return vec4(edge,seed,bow,mix(0.13,crown,shoulder));
}
