// A narrow range of cyan texels carries the light on sculk. A triggered
// sensor uses a distinct block-state tag and retains the vanilla animation.
vec3 hnCaveMaterial(int kind,vec3 p,vec3 n,vec3 base,vec2 lm,float pixel,vec3 lit) {
    if(kind!=124 && kind!=125 && kind!=133) return lit;
    vec2 uv=p.xz+vec2(0.46,0.91)*p.y;
    float field=hnNoise(uv*1.38);
    float fade=1.0-smoothstep(0.045,0.18,pixel);
    if(kind==124) {
        // Three neighboring viewing directions resolve the violet and
        // amber edges of a facet. This models dispersion inside opaque rock.
        vec2 f=floor(uv*4.0+field);
        vec3 facet=vec3(hnHash(f),hnHash(f+2.1),hnHash(f-5.1))-0.5;
        vec3 axis=normalize(n+facet*0.81);
        vec3 view=cameraPosition-p;
        float facing=abs(dot(axis,view))*inversesqrt(max(dot(view,view),0.001));
        vec3 shift=(vec3(facing)-vec3(0.59,0.633,0.673))*15.0;
        vec3 fire=exp2(-shift*shift);
        float available=max(lm.x*lm.x,lm.y*lm.y);
        return lit+(0.045*base+0.29*fire*fade)*available*(0.2+0.8*field);
    }
    float vein=smoothstep(0.012,0.19,min(base.g,base.b)-base.r)*fade;
    float distanceField=length(mod(uv+7.0,14.0)-7.0);
    float t=frameTimeCounter*1.57079633;
    float pulse=0.5+0.5*cos(distanceField*2.44-t+field*3.25);
    float energy=(0.11+0.78*pulse*pulse)*(0.4+field);
    if(kind==133) energy+=1.55;
    return lit+vec3(0.018,0.74,1.21)*vein*energy;
}
