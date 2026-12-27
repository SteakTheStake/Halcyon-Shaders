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
        #if HN_SURFACE_DETAIL > 0 && HN_NATURAL_RELIEF == 1 && HN_DIAGNOSTIC == 0
            vec3 p=cameraPosition+relative;
            float micro=1.0-smoothstep(0.009,0.043,footprint);
        #else
            vec3 p=hnEffectPos(relative);
        #endif
        // Keep each bed continuous over steps. A second, steeper bedding
        // plane crosses the vertical joints rather than following them.
        vec2 bed=vec2(0.78*p.x+0.62*p.z,0.78*p.z-0.62*p.x);
        vec2 strata=vec2(bed.x-0.57*bed.y,1.82*p.y+0.13*bed.y);
        bed.y+=p.y*(basalt ? 0.68 : 0.93);
        float resolved=1.0-smoothstep(0.08,0.40,footprint);
        float fine=1.0-smoothstep(0.025,0.15,footprint);
        float chamber=hnNoise(bed*0.40+vec2(0.29,-0.12)*p.y);
        float folds=hnNoise(bed*1.78+vec2(chamber*0.63,0.27*p.y));
        float dust=mix(0.5,hnNoise(bed*6.77+vec2(p.y*1.8,3.21)),fine);
        float grain=mix(0.5,hnNoise(strata*1.61+0.31*folds),resolved);
        float heat=smoothstep(0.82,0.99,blockLight);
        float vent=heat*smoothstep(0.41,0.73,0.64*chamber+0.36*folds);
        vec3 rock=basalt ? vec3(0.44,0.53,0.66) : vec3(0.75,0.58,0.57);
        float clinker=0.15*chamber+0.31*folds+0.31*grain+0.23*dust;
        base*=rock*(0.93+0.77*(clinker-0.5)*resolved);

        // Soot gathers in sheltered hollows. Pale ash settles on upper
        // faces, breaking up at hot vents and leaving steep walls bare.
        float shelter=1.0-clamp(ao,0.0,1.0);
        float deposit=0.46*chamber+0.34*folds+0.20*dust+0.16*shelter;
        float ash=smoothstep(0.48,0.78,deposit)*smoothstep(0.48,0.98,face.y);
        ash*=min(0.86,0.59*strength)*(1.0-0.90*vent)*mix(0.55,1.0,resolved);
        vec3 powder=vec3(0.19,0.18,0.172)*(0.66+0.42*dust+0.24*hnLuma(base));
        base=mix(base*(1.0-0.26*shelter),powder,ash);
        normal=normalize(mix(normal,face,0.56*ash));

        // Thin hot pockets break through the porous layer. Darken the
        // margins of a joint even where the cooler shell still covers it.
        if(vent*resolved<=0.001) return vec3(0.0);
        vec2 uv=bed*(basalt ? 1.43 : 1.71);
        uv+=vec2(0.43*(folds-0.5)+0.13*(grain-0.5),0.50*(chamber-0.5)+0.11*(dust-0.5));
        #if HN_SURFACE_DETAIL > 0 && HN_NATURAL_RELIEF == 1 && HN_DIAGNOSTIC == 0
            // At arm's length the fracture steps around individual grains.
            float chips=hnNoise(strata*6.42+vec2(folds,grain));
            uv+=vec2(0.064,-0.038)*(chips-0.5)*micro;
            dust=mix(dust,chips,0.44*micro);
        #endif
        float seam=hnFracture(uv,footprint*1.45);
        float pockets=smoothstep(0.41,0.74,0.71*grain+0.29*dust);
        // The underside is mostly insulated, with a few deep openings.
        // Reduce their area while allowing exposed cores to stay hot.
        float opening=vent*pockets;
        float underside=max(0.0,-face.y);
        opening=mix(opening,0.78*opening*opening*opening,underside);
        float orientation=mix(0.44,1.0,abs(face.y));
        float core=seam*opening*resolved*orientation;
        base*=1.0-0.62*seam*vent*resolved;
        vec3 amber=mix(vec3(1.0,0.036,0.004),vec3(1.0,0.265,0.016),
                       smoothstep(0.09,0.72,core));
        return amber*(core*(0.29+2.32*seam)*strength*HN_LAVA_INTENSITY);
    #endif
}
