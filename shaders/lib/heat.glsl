// Nether rock. Block light supplies a local heat estimate. Only the
// fissures emit, so the atlas and ash retain their ordinary light response.
// Use the unperturbed face for ash deposition on ledges.
vec3 hnHeatSurface(int kind,vec3 relative,vec3 face,float footprint,
                   float blockLight,float ao,inout vec3 base,inout vec3 normal) {
    #if HN_THERMAL == 0
        return vec3(0.0);
    #else
        if(kind!=110 && kind!=126) return vec3(0.0);
        bool basalt=kind==110;
        float strength=HN_THERMAL==2 ? 1.52 : 1.0;
        vec3 p=hnEffectPos(relative);
        // Continuous across block edges. Slow vertical variation draws
        // long veins down basalt columns and shorter ones in netherrack.
        vec2 bed=vec2(0.78*p.x+0.62*p.z,0.78*p.z-0.62*p.x);
        bed.y+=p.y*(basalt ? 0.36 : 0.93);
        float resolved=1.0-smoothstep(0.08,0.40,footprint);
        float fine=1.0-smoothstep(0.025,0.15,footprint);
        float chamber=hnNoise(bed*0.40+vec2(0.29,-0.12)*p.y);
        float folds=hnNoise(bed*1.78+vec2(chamber*0.63,0.27*p.y));
        float dust=mix(0.5,hnNoise(bed*6.77+vec2(p.y*1.8,3.21)),fine);
        float heat=smoothstep(0.73,0.965,blockLight);
        float vent=heat*smoothstep(0.24,0.77,0.71*chamber+0.29*folds);
        vec3 rock=basalt ? vec3(0.48,0.58,0.71) : vec3(0.93,0.66,0.62);
        base*=rock*(0.89+0.20*chamber+0.21*(folds-0.5)*resolved);

        // Soot gathers in sheltered hollows. Pale ash settles on upper
        // faces, breaking up at hot vents and leaving steep walls bare.
        float shelter=1.0-clamp(ao,0.0,1.0);
        float deposit=0.46*chamber+0.34*folds+0.20*dust+0.16*shelter;
        float ash=smoothstep(0.48,0.78,deposit)*smoothstep(0.48,0.98,face.y);
        ash*=min(0.86,0.59*strength)*(1.0-0.90*vent)*mix(0.55,1.0,resolved);
        vec3 powder=vec3(0.218,0.204,0.191)*(0.72+0.36*dust+0.24*hnLuma(base));
        base=mix(base*(1.0-0.26*shelter),powder,ash);
        normal=normalize(mix(normal,face,0.56*ash));

        // Reuse the cooling plate distance from lava.glsl. A second field
        // bends the joints, leaving some sections cold along the same seam.
        if(vent*resolved<=0.001) return vec3(0.0);
        vec2 uv=bed*(basalt ? 1.29 : 1.58);
        uv+=vec2(0.42*(folds-0.5),0.55*(chamber-0.5)+0.14*(dust-0.5));
        float seam=hnFracture(uv,footprint*1.45);
        float core=seam*vent*resolved;
        base*=1.0-0.53*core;
        vec3 amber=mix(vec3(1.0,0.063,0.006),vec3(1.0,0.42,0.047),
                       smoothstep(0.09,0.82,core));
        return amber*(core*(0.42+2.26*seam)*strength*HN_LAVA_INTENSITY);
    #endif
}
