uniform sampler3D hnStreamMap;

// Stream texels store XZ velocity, local strain and signed occupancy/height.
vec4 hnStreamCell(ivec3 cell,out int events) {
    events=0;
    if(any(lessThan(cell,ivec3(0))) ||
       any(greaterThanEqual(cell,textureSize(hnStreamMap,0)))) return vec4(0.0);
    vec4 data=texelFetch(hnStreamMap,cell,0);
    events=max(0,int(data.w)-1)/64;
    data.w-=64.0*float(events);
    return data;
}

vec4 hnStreamCell(ivec3 cell) {
    int unused;
    return hnStreamCell(cell,unused);
}

float hnFallImpact(int events,vec2 offset) {
    vec4 edge=vec4(offset.x,1.0-offset.x,offset.y,1.0-offset.y);
    float d=1.0;
    for(int k=0;k<4;++k) if((events & (1<<k))!=0) d=min(d,edge[k]);
    return 1.0-smoothstep(0.0,0.64,d);
}

bool hnStreamLink(float a,float b) {
    return min(a,b)>0.0 && abs(a-b)<=24.0;
}

vec3 hnStreamSample(ivec3 cell,vec2 offset,vec4 center,inout float impact) {
    vec2 f=offset-0.5;
    ivec3 sx=ivec3(int(sign(f.x)),0,0);
    ivec3 sz=ivec3(0,0,int(sign(f.y)));
    int eastEvents, northEvents;
    vec4 a=hnStreamCell(cell+sx,eastEvents);
    vec4 b=hnStreamCell(cell+sz,northEvents);
    vec4 c=hnStreamCell(cell+sx+sz);
    bool east=hnStreamLink(center.w,a.w);
    bool north=hnStreamLink(center.w,b.w);
    bool corner=east && north && hnStreamLink(a.w,c.w) && hnStreamLink(b.w,c.w);
    // Continue a plunge around the end of the sheet. An axis-only mask
    // leaves square cutouts at convex corners of a waterfall.
    if((east && (eastEvents & (f.y<0.0 ? 4 : 8))!=0) ||
       (north && (northEvents & (f.x<0.0 ? 1 : 2))!=0)) {
        float distanceToCorner=length(0.5-abs(f));
        impact=max(impact,1.0-smoothstep(0.0,0.64,distanceToCorner));
    }
    // Interpolate only within this connected sheet. At a dry face, fade the
    // perpendicular component and leave the along-bank current undisturbed.
    vec2 w=abs(f);
    vec4 weights=vec4((1.0-w.x)*(1.0-w.y),east ? w.x*(1.0-w.y) : 0.0,
                      north ? (1.0-w.x)*w.y : 0.0,corner ? w.x*w.y : 0.0);
    vec3 field=(center.xyz*weights.x+a.xyz*weights.y+b.xyz*weights.z+c.xyz*weights.w)
               /dot(weights,vec4(1.0));
    vec2 atten=1.0-smoothstep(vec2(0.18),vec2(0.50),w);
    if(!east) field.x*=atten.x;
    if(!north) field.y*=atten.y;
    return field;
}

// One reseed interval spans less than a block. Test both crossed faces
// and the diagonal so a tracer cannot tunnel through a post or dry corner.
vec2 hnStreamTrace(ivec3 cell,vec2 offset,float level,vec2 travel) {
    if(level<=0.0) return travel;
    ivec2 shift=ivec2(floor(offset-travel));
    if(all(equal(shift,ivec2(0)))) return travel;
    vec2 span=mix(offset,1.0-offset,lessThan(travel,vec2(0.0)));
    vec2 limit=span/max(abs(travel),vec2(0.00001));
    float stop=1.0;
    float a=level, b=level;
    if(shift.x!=0) a=hnStreamCell(cell+ivec3(shift.x,0,0)).w;
    if(shift.y!=0) b=hnStreamCell(cell+ivec3(0,0,shift.y)).w;
    if(!hnStreamLink(level,a)) stop=min(stop,limit.x);
    if(!hnStreamLink(level,b)) stop=min(stop,limit.y);
    if(shift.x!=0 && shift.y!=0) {
        float c=hnStreamCell(cell+ivec3(shift.x,0,shift.y)).w;
        if(!hnStreamLink(a,c) || !hnStreamLink(b,c)) stop=min(stop,max(limit.x,limit.y));
    }
    return travel*(stop<1.0 ? max(0.0,stop-0.002) : 1.0);
}

#if HN_CURRENT == 3
vec3 hnFlowSurvey(vec4 sampleData,vec2 offset,bool ordinary) {
    if(!ordinary) return vec3(0.38,0.10,0.83);
    if(sampleData.w<=0.0) return vec3(0.78,0.018,0.21);
    float speed=length(sampleData.xy);
    vec3 color=mix(vec3(0.009,0.036,0.095),vec3(0.018,0.46,0.51),smoothstep(0.0,0.84,speed));
    color=mix(color,vec3(1.0,0.38,0.04),smoothstep(0.22,0.93,sampleData.z));
    if(speed<0.04) return color;
    vec2 axis=sampleData.xy/speed;
    vec2 p=vec2(dot(offset-0.5,axis),dot(offset-0.5,vec2(-axis.y,axis.x)));
    float end=0.14+0.18*min(speed,1.0);
    float shaft=max(abs(p.x)-end,abs(p.y)-0.021);
    float wing=max(abs(p.x-end+0.09)-0.09,abs(abs(p.y)+0.71*(p.x-end))-0.032);
    return mix(color,vec3(1.8,2.1,2.3),1.0-smoothstep(0.0,0.025,min(shaft,wing)));
}
#endif
