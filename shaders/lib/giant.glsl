// Wind and opacity in local planet coordinates. Curl adjacent bands around
// counter-rotating eyes before stretching the finer eddies along each jet.
vec2 hnGiantVortex(inout vec2 uv, vec2 center, vec2 span, float circulation) {
    vec2 d=(uv-center)/span;
    float r2=dot(d,d);
    float a=circulation*exp2(-1.48*r2);
    uv+=(mat2(cos(a),sin(a),-sin(a),cos(a))*d-d)*span;
    return vec2(sqrt(r2),a);
}

// A separate high condensation layer. Sample it along the camera and
// sunlight paths, using the same moving filaments for both optical depths.
float hnHighBanks(vec2 uv,float drift,float fine) {
    vec2 wind=vec2(drift,0.0);
    float front=hnNoise(uv*vec2(8.0,18.0)-wind);
    float curls=hnNoise(uv*vec2(20.0,41.0)+wind+2.1*front);
    float bank=hnNoise(uv*vec2(53.0,104.0)+vec2(curls,front)*2.6-wind);
    float plume=0.53*front+0.32*curls+0.15*mix(0.5,bank,fine);
    return smoothstep(0.43,0.79,plume);
}

vec3 hnGas(vec3 q, vec3 v, vec3 sun, float time, float w) {
    vec3 normal=normalize(q-clamp(q,vec3(-hnCore),vec3(hnCore)));
    vec3 radial=normalize(q);
    vec3 deck=normalize(mix(normal,radial,0.90));
    float facing=clamp(dot(normal,v),0.0,1.0);
    float direct=dot(deck,sun);
    float beam=max(0.0,direct);
    const vec3 east=normalize(vec3(1.0,0.0,-0.43));
    vec2 st=vec2(dot(east,radial),radial.y);
    float phase=mod(time,3600.0)*(6.28318530718/3600.0);
    float wind=sin(11.0*phase);
    float highWind=sin(19.0*phase+1.5);
    float front=hnNoise(st*vec2(3.2,8.0)+vec2(0.36*wind,1.3));
    // Rolls along each interface grow at different rates. Curl the incoming
    // field at several scales so the eyewall also breaks into filaments.
    vec2 flow=st+vec2(0.03*wind,0.021*front);
    float shear=hnNoise(flow*vec2(8.0,14.3)+2.3*front);
    float wake=hnNoise(flow*vec2(23.2,30.9)+vec2(3.1*shear,2.5*front));
    float billows=hnNoise(flow*vec2(55.0,72.0)+vec2(3.4*wake,2.7*shear));
    float threads=hnNoise(flow*vec2(123.0,171.0)+vec2(1.9*billows,2.2*wake));
    float close=exp2(-16300.0*w*w);
    vec2 uv=st+0.027*(front-0.5)+0.024*(vec2(shear,wake)-0.5)
          +0.009*(vec2(billows,shear)-0.5)+0.005*close*(vec2(threads,billows)-0.5);
    vec2 cyclone=hnGiantVortex(uv, vec2(-0.33+0.037*sin(9.0*phase),0.31),
                               vec2(0.235,0.141),4.6+0.51*sin(23.0*phase));
    vec2 oval=hnGiantVortex(uv, vec2(-0.09+0.061*wind,0.625),vec2(0.105,0.065),-3.8);
    vec2 small=hnGiantVortex(uv, vec2(-0.67-0.052*wind,0.064),vec2(0.098,0.054),4.2);
    float stretch=1.0+0.6*(abs(cyclone.y)+abs(oval.y)+abs(small.y));
    float px=w*stretch/max(facing,0.28);
    float fine=exp2(-8500.0*px*px);
    float eddies=hnNoise(uv*vec2(6.1,12.7)+vec2(wind,2.9*front));
    float folds=hnNoise(uv*vec2(12.0,27.0)+vec2(-wind,3.6*eddies));
    float lace=hnNoise(uv*vec2(32.0,83.0)+vec2(wind+folds,2.7*folds));
    uv.x+=0.041*(eddies-0.5)+0.014*(folds-0.5);
    uv.y+=0.074*(front-0.5)+0.051*(eddies-0.5)+0.023*(folds-0.5)+0.009*(lace-0.5)*fine;

    // Indigo methane windows alternate with copper aerosols at depth.
    float lat=uv.y;
    float tide=0.49+0.25*sin(21.0*lat+0.18)+0.15*sin(41.0*lat+1.0)
              +0.13*(folds-0.5)+0.068*sin(111.0*lat)*fine;
    float rust=0.5+0.5*sin(17.0*lat+2.55+0.57*eddies);
    vec3 deep=mix(vec3(0.014,0.082,0.18),vec3(0.067,0.43,0.49),tide);
    deep=mix(deep,mix(vec3(0.30,0.043,0.023),vec3(1.02,0.43,0.135),tide),
             smoothstep(0.24,0.9,rust));
    float radius=cyclone.x+0.080*(folds-0.5);
    float core=1.0-smoothstep(0.29,0.80,radius);
    float wall=exp2(-55.0*(radius-0.77)*(radius-0.77));
    float eye=exp2(-39.0*radius*radius);
    deep=mix(deep,vec3(0.98,0.195,0.058)*(0.27+tide),core);
    deep*=1.0-0.83*eye;
    deep*=0.68+0.42*folds+0.22*mix(0.5,lace,fine);

    // Preserve the photographic storms at the bottom of the weather column.
    // Longitude closes after an integer number of turns of the Iris clock.
    vec2 globe=hnAtlasDirection(radial);
    float turns=mod(time,3600.0)/3600.0;
    float poles=smoothstep(0.925,0.999,abs(radial.y));
    vec2 deepUV=globe+vec2(turns+0.021*wind*sin(globe.y*27.0),0.0);
    deepUV+=vec2(0.011,0.004)*(vec2(folds,eddies)-0.5)*(1.0-poles);
    vec3 deckMap=hnLinear(hnPlanetMap(hnJet,deepUV,w/max(facing,0.22)));
    deep=mix(deep,deckMap*vec3(1.08,1.03,1.1),0.89*(1.0-poles));
    // Thin shells above the lower deck. For each path, split the offset
    // into radial and tangential motion, then project back to cloud UV.
    vec3 sight=(v-radial*dot(v,radial))/max(facing,0.26);
    vec3 light=(sun-radial*dot(sun,radial))/max(beam,0.22);
    vec2 parallax=vec2(dot(sight,east),sight.y);
    vec2 offset=vec2(dot(light,east),light.y);
    float bank=hnHighBanks(uv+0.016*parallax,highWind,fine);
    float blocker=hnHighBanks(uv+0.016*offset,highWind,fine);
    // The higher ammonia deck overtakes the red spot. Its projected
    // attenuation follows the sun while the visible wisps follow the eye.
    vec2 cirrusUV=globe+vec2(2.0*turns+0.028*highWind,0.012*(front-0.5));
    vec2 scaleUV=vec2(0.0039,-0.0074);
    float overcast=hnPlanetMap(hnCirrus,cirrusUV+scaleUV*parallax,w).r;
    float shadeCloud=hnMapTap(hnCirrus,cirrusUV+scaleUV*offset).r;
    bank=mix(bank,overcast,0.75*(1.0-poles));
    blocker=mix(blocker,shadeCloud,0.75*(1.0-poles));
    float silver=exp2(-9.0*oval.x*oval.x)+exp2(-9.0*small.x*small.x);
    float ice=(0.025+1.33*bank+0.19*smoothstep(0.56,0.84,tide)+0.30*wall+0.52*silver)
             *(1.0-0.75*core);
    float path=1.0/max(facing,0.23);
    float transmission=exp2(-ice*path);
    float shadow=exp2(-1.23*blocker/max(beam,0.31));
    vec3 iceColor=mix(vec3(0.63,0.88,1.0),vec3(1.09,0.83,0.56),rust);
    vec3 cloud=mix(iceColor*(0.73+0.38*bank+0.29*(bank-blocker)),
                   deep*(0.39+0.61*shadow),transmission);

    // Broken lines of cumulus along shear fronts. Sample a short distance
    // up-sun to shade their lee sides without derivatives on partial quads.
    vec2 ribUV=flow*vec2(74.0,123.0)+vec2(1.8*wake,3.4*billows+3.3*folds);
    float rib=hnNoise(ribUV);
    float lee=hnNoise(ribUV+0.61*offset);
    float density=0.61*rib+0.39*threads;
    float ridge=exp2(-38.0*abs(folds+0.21*(billows-0.5)-0.52));
    float walls=clamp(0.19+0.34*bank+0.39*wall+0.37*ridge,0.0,1.0);
    float high=close*walls*(1.0-0.87*eye);
    cloud*=1.0+high*(0.85*(rib-lee)+0.41*(density-0.5));
    cloud=mix(cloud,iceColor,high*(0.31*ridge+0.69*smoothstep(0.54,0.81,density)));

    // The lower cobalt jets are visible through the thin ammonia veil.
    // Use the measured deck chroma to retain their filament edges.
    float methane=smoothstep(-0.088,0.029,deckMap.b-deckMap.r)
                  *(1.0-poles)*(1.0-0.5*bank);
    cloud=mix(cloud,vec3(0.030,0.235,0.47)+0.68*deckMap,0.92*methane);
    float shade=1.0;
    if(q.y<0.0 && direct>0.0) {
        float r=hnOrbit(q.xz-sun.xz*(q.y/sun.y));
        shade-=0.76*hnRings(r,max(0.018,w)).a;
    }
    float lit=smoothstep(-0.106,0.155,direct);
    vec3 lightColor=vec3(0.0045,0.009,0.021)+lit*shade*(0.052+1.33*beam);
    vec3 color=cloud*lightColor;
    // March a shallow aerosol volume from the deck out toward the eye.
    // Denser folds rise higher. Each segment covers a longer path near the
    // limb, and samples up-sun to separate lit tops from their umbra.
    vec3 dustLight=lightColor+vec3(0.22,0.088,0.022)*exp2(-48.0*direct*direct);
    vec2 jet=vec2(-0.74*wind,1.7*folds);
    float veil=hnNoise(uv*vec2(8.3,35.1)+jet);
    vec2 shearWind=vec2(highWind,3.3*veil);
    #if HN_CLOUD_STEPS >= 15
        const int slices=HN_CLOUD_STEPS/3;
    #elif HN_CLOUD_STEPS >= 9
        const int slices=4;
    #else
        const int slices=2;
    #endif
    for(int i=0;i<slices;i++) {
        float h=(float(i)+0.5)/float(slices);
        vec2 column=uv+(0.02+0.019*h)*parallax;
        vec2 windUV=column*vec2(37.0,146.0)+shearWind+h*vec2(0.86+0.25*wind,0.41);
        float wisps=hnNoise(windUV);
        float density=smoothstep(0.42,0.78,veil+0.45*(wisps-0.5)*fine-0.12*h);
        float upwind=hnNoise(windUV+vec2(0.26,0.92)*offset);
        float incoming=exp2(-1.9*(1.0-h)*upwind*veil);
        float transparency=exp2(-0.65*path*density/float(slices));
        vec3 scatter=mix(vec3(0.80,0.32,0.12),vec3(1.18,0.88,0.63),h);
        color=mix(scatter*incoming*dustLight,color,transparency);
    }
    float slant=1.0-facing;
    color=mix(color,vec3(0.24,0.49,0.83)*lightColor,0.44*slant*slant*slant);

    #if HN_PLANET_LIGHTNING == 1
        // One slow cell every twelve seconds. The vein and fork stay fixed
        // inside a small falloff envelope. High clouds absorb the discharge.
        float event=mod(time,3600.0)/12.0;
        float age=fract(event);
        vec2 cell=vec2(0.31,0.39)+(hnHash(vec2(floor(event),7.0))-0.5)*vec2(0.14,0.31);
        vec2 delta=(st-cell)*vec2(7.8,12.8);
        float pulse=smoothstep(0.0,0.034,age)*(1.0-smoothstep(0.034,0.17,age));
        float wire=delta.x+0.39*(lace-0.5)+0.21*delta.y;
        float fork=abs(wire+0.51*delta.y)+max(delta.y,0.0);
        float vein=exp2(-23.0*min(abs(wire),fork));
        color+=vec3(0.18,0.47,1.02)*pulse*exp2(-3.7*dot(delta,delta))
              *(0.29+0.51*bank+0.76*vein)*(0.54+0.46*transmission)*(1.0-lit);
    #endif
    return color;
}
