#ifndef HN_SKY_GLSL
#define HN_SKY_GLSL
const vec3 hnMolecularDepth=vec3(0.051,0.119,0.283);
const vec3 hnAerosolTint=vec3(1.0,0.97,0.92);
// Effective RGB absorption along one vertical column. This small term
// removes light instead of being scattered back into the line of sight.
const vec3 hnAbsorption=vec3(0.006,0.014,0.002);

// Henyey-Greenstein relative to uniform scattering. Restrict g below one
// so even a pixel pointed straight at the light has finite radiance.
float hnPhase(float mu, float g) {
    float d = 1.0 + g * g - 2.0 * g * clamp(mu, -1.0, 1.0);
    return (1.0 - g * g) * inversesqrt(d) / d;
}

#include "/lib/moon.glsl"
float hnMoonLitFraction() {
    return 0.5+0.5*cos(float(moonPhase)*0.7853981634);
}

// A single effective optical column instead of a second full sky march.
// Returning this same radiance for geometry and empty sky closes the horizon.
vec3 hnAir(vec3 ray, vec3 sun, float rain) {
    float mu = dot(ray, sun);
    float column = hnAirMass(ray);
    float day = hnDay(sun);
    float dusk = smoothstep(-0.19, 0.005, sun.y)
               * (1.0 - smoothstep(0.06, 0.45, sun.y));
    float low = 1.0 - exp(-0.142 * (column - 0.99));
    // RGB optical depths. Short wavelengths scatter out of the beam first.
    vec3 scattered = 1.0 - exp(-column * hnMolecularDepth);
    float rayleigh = 0.75 * (1.0 + mu * mu);
    vec3 blue = scattered * (1.22 * rayleigh + 0.42) * vec3(0.67, 0.91, 1.21);
    blue = mix(blue, vec3(0.91, 1.12, 1.37), low * low);
    vec3 night = mix(vec3(0.004, 0.009, 0.028), vec3(0.025, 0.043, 0.082), low);
    vec3 sky = mix(night, blue, day);

    // At grazing solar elevations the lowest air receives a reddened beam.
    float forward = max(0.0, mu);
    vec3 twilight = mix(vec3(0.041, 0.092, 0.229), vec3(0.645, 0.247, 0.21), low);
    twilight += vec3(1.29, 0.405, 0.036) * low * forward * forward;
    sky = mix(sky, twilight, dusk);
    // Long paths near the setting sun carry amber light. The opposite
    // horizon keeps a cool shadow below a thin band of rose.
    float late = hnLateSun(sun);
    float altitude = max(0.0,ray.y);
    float band = exp2(-4.9 * altitude);
    float west = smoothstep(-0.29,0.93,mu);
    float rose = max(0.0,4.0*band*(1.0-band));
    vec3 evening = mix(vec3(0.26,0.344,0.513),vec3(1.31,0.44,0.104),west);
    evening += rose * mix(vec3(0.32,0.078,0.06),vec3(0.38,0.12,0.033),west);
    float warmth = late*(1.0-0.54*dusk);
    sky = mix(sky,evening,min(1.0,warmth*(1.38*band+0.19*rose)));
    float haze = 0.027 + 0.039 * low;
    vec3 aureole = hnSunTint(sun) * (haze * hnPhase(mu, 0.768) * smoothstep(-0.104, 0.09, sun.y));
    aureole += vec3(0.004, 0.007, 0.011) * hnPhase(-mu, 0.741) * (1.0 - day) * hnMoonLitFraction();
    vec3 overcast = mix(vec3(0.014, 0.024, 0.042), vec3(0.138, 0.195, 0.241), day);
    overcast *= 1.0 + 1.36 * low;
    vec3 radiance=mix(sky, overcast, rain * 0.94) + aureole * hnAerosolTint * (1.0 - rain);
    #if HN_ECLIPSE > 0
        float e=hnSolarCoverage()*smoothstep(0.0,0.16,sun.y);
        radiance*=mix(vec3(1.0),vec3(0.018,0.029,0.055),e*e*(1.0-0.65*rain));
    #endif
    #if HN_TERRAIN_AIR == 1
        float thin=smoothstep(100.0,262.0,cameraPosition.y)*day*altitude*(1.0-rain);
        radiance*=mix(vec3(1.0),vec3(0.51,0.68,0.90),thin);
    #endif
    return radiance*exp(-0.5*column*hnAbsorption);
}

#include "/lib/wind.glsl"

// A star's support stays inside its cell. Broaden unresolved points and
// reduce their peak to keep the integrated light stable as resolution falls.
vec3 hnPinpoints(vec2 cell,float threshold,float footprint,float time) {
    vec2 key=floor(cell);
    float seed=hnHash(key);
    if (seed<=threshold) return vec3(0.0);
    vec2 offset=vec2(hnHash(key+18.3),hnHash(key-7.6));
    vec2 delta=fract(cell)-(0.245+0.51*offset);
    float rank=(seed-threshold)/(1.0-threshold);
    float power=rank*rank;
    float rare=power*power;
    float radius=0.084+0.079*power;
    float area=radius*radius;
    float filtered=area+0.54*footprint*footprint;
    float d2=dot(delta,delta);
    float point=exp2(-2.6*d2/min(0.044,filtered))*(area/filtered);
    point*=1.0-smoothstep(0.033,0.058,d2);
    float pulse=0.97+0.03*sin(time*1.57079633+48.0*offset.x);
    vec3 color=mix(vec3(0.58,0.77,1.0),vec3(1.0,0.79,0.57),offset.y*offset.y);
    return color*point*pulse*(0.135+0.48*power+1.75*rare*rare*power);
}

// Equal-area projection centred on the moon. Its singularity is below
// the visible sky whenever the stars are lit. No longitude seam at north.
vec2 hnStellarMap(vec3 frame) {
    return frame.xz*inversesqrt(max(0.001,1.0+frame.y));
}
float hnSkyPixel() {
    return 1.4142*max(0.15,abs(gbufferProjectionInverse[1][1]))/max(1.0,viewHeight);
}
vec3 hnStars(vec3 frame,float time) {
    return hnPinpoints(hnStellarMap(frame)*146.0,0.944,146.0*hnSkyPixel(),time);
}

// Rotate with the actual celestial clock, including a stopped day cycle.
// This basis is evaluated at night only, with moon.y above 0.04. Undo the
// orbit tilt at culmination to aim the same rift over the coast at midnight.
vec3 hnNightSky(vec3 ray,vec3 moon,float time,bool reflection) {
    vec3 pole=normalize(vec3(0.0,-moon.z,moon.y));
    vec3 frame=vec3(dot(ray,cross(moon,pole)),dot(ray,moon),dot(ray,pole));
    vec2 uv=hnStellarMap(frame);
    vec3 equator=vec3(frame.x,mat2(pole.z,-pole.y,pole.y,pole.z)*frame.yz);
    float lat=dot(equator,vec3(0.625,-0.447,0.64));
    float contrast=1.0-hnMoonLitFraction()*(0.22+0.71*smoothstep(0.25,0.994,frame.y));
    vec3 stars=reflection ? vec3(0.0) : hnStars(frame,time);
    if (abs(lat)<0.48) {
        // The broad stellar disc and the bifurcating dust lane share a
        // displacement field. Keep their silhouettes in reflected light.
        float mass=hnNoise(uv*6.3+7.4);
        vec2 cloud=uv*17.4+vec2(2.7,-1.6)*mass;
        float knots=hnNoise(cloud);
        float bend=0.11*(mass-0.5)+0.064*(knots-0.5);
        float h=lat+bend;
        float width=1.27-0.58*mass;
        float band=exp2(-67.0*h*h*width)*(1.0-smoothstep(0.32,0.48,abs(lat)));
        float fine=0.5;
        if (!reflection) {
            vec2 thread=mat2(2.31,1.47,-1.47,2.31)*cloud+1.18*knots;
            fine=hnNoise(thread);
            #if HN_CLOUD_STEPS >= 7
                fine+=0.47*(hnNoise(thread*3.14-1.25*fine)-0.5);
            #endif
        }
        float ridge=h+0.065*(knots-0.5)+0.029*(fine-0.5);
        float fork=ridge+0.11*(mass-0.16);
        float dust=max(exp2(-1810.0*ridge*ridge),0.71*exp2(-3560.0*fork*fork));
        float extinction=1.0-dust*smoothstep(0.055,0.60,1.0-fine)*0.92;
        float clumps=smoothstep(0.19,0.91,0.37*mass+0.32*knots+0.31*fine);
        float warm=smoothstep(0.43,0.96,dot(equator,vec3(-0.50,0.37,0.78)));
        vec3 tint=mix(vec3(0.031,0.057,0.108),vec3(0.116,0.080,0.064),warm*clumps);
        vec3 disc=tint*(0.12+1.32*clumps*clumps);
        // Fine, remote stars disappear behind the dust. Nearby bright
        // stars stay visible in front. Filter the unresolved layer on water.
        #if HN_CLOUD_STEPS >= 5
            if (!reflection)
                disc+=0.47*hnPinpoints(uv*229.0+31.6,0.79,229.0*hnSkyPixel(),time);
        #endif
        stars+=band*extinction*disc;
    }
    return stars*contrast;
}

// Cloud space is shared by visible banks, reflected banks and ground light.
// The slow circular advection closes at the hour wrap of frameTimeCounter.
const mat2 hnCloudTurn = mat2(1.68, 1.26, -1.26, 1.68);
vec2 hnBankOrigin(vec2 world, float time) {
    vec2 wind=hnWind(time);
    return world * 0.00565 + 5.4 * vec2(-wind.y,wind.x);
}
vec2 hnBankBase(vec3 dir, float altitude) {
    float travel = max(62.0, 372.0 - altitude) * inversesqrt(dir.y * dir.y + 0.010);
    return dir.xz * (0.00565 * travel);
}
vec2 hnBankThickness(vec3 dir) {
    // Compress oblique paths to avoid skipping whole banks at low sample counts.
    return dir.xz * (0.46 * inversesqrt(dir.y * dir.y + 0.125));
}
vec2 hnRollUV(vec2 p, float h, float time) {
    return hnCloudTurn * p + vec2(8.6 + 0.36 * sin(time * 0.00872664626), 3.9 + h * 0.34);
}
#include "/lib/climate.glsl"
float hnCover(float rain) {
    float threshold=0.551-0.19*rain;
    #if HN_BIOME_AIR == 1
        // Use the same threshold for the deck, its shadows and reflected sky.
        threshold+=(1.0-rain)*(0.066*hnDustAir+0.027*hnReefAir-0.043*hnSeaAir
                      -0.025*hnMarshAir-0.019*hnPineAir-0.030*hnAlpineAir);
    #endif
    return threshold;
}
#include "/lib/storm.glsl"

float hnCloudVisibility(vec3 relative, vec3 sun, float rain, float time) {
#if HN_CLOUD_STEPS > 0
    vec3 dir = sun.y < 0.0 ? -sun : sun;
    float weight = smoothstep(0.022, 0.205, dir.y);
    if (weight <= 0.0) return 1.0;
    vec3 world = cameraPosition + relative;
    vec2 p = hnBankOrigin(world.xz, time) + hnBankBase(dir, world.y)
           + hnBankThickness(dir) * 0.34;
    // Coarse cloud density at the light ray's intersection with the deck.
    float field = 0.56 * hnNoise(p) + 0.255 * hnNoise(hnRollUV(p, 0.34, time)) + 0.0925;
    return 1.0 - 0.68 * weight * smoothstep(-0.042, 0.158, field - hnCover(rain));
#else
    return 1.0;
#endif
}

#if HN_CLOUD_STEPS > 0
float hnCloudThreshold(float h, float cover) {
    float crown = h - 0.36;
    float h2 = h * h;
    return cover + 0.45 * crown * crown + 0.084 * h2 * h2 * h2;
}

// Shear the smaller lobes back across the main roll. Use this same shape
// along the light ray to distinguish exposed shoulders from shaded folds.
vec2 hnCloudLobe(vec2 q, float h, float roll) {
    // The updraft folds one edge of each turret over its neighbour.
    return hnCloudTurn * q + vec2(1.72 - h * 0.6, 4.13 + h * 0.23)
           + (roll - 0.5) * vec2(-0.61,1.09);
}

// Integrate opacity, attenuated direct light and hemispheric fill. Optical
// depth at each step depends on view path length, independent of step count.
vec3 hnCloudLayer(vec2 base, vec2 span, vec3 lightDir, float rain,
                  float time, bool reflection) {
    int count = reflection ? max(2, (HN_CLOUD_STEPS + 2) / 3) : HN_CLOUD_STEPS;
    float stride = 1.0 / float(count);
    float opticalStep = (5.8 + 3.2 * rain) * stride * (1.0 + 0.52 * dot(span, span));
    float cover = hnCover(rain);
    float transmit = 1.0;
    vec2 scatter = vec2(0.0);
    vec2 lightStep = hnBankThickness(lightDir);
    float jitter=reflection ? 0.0 : 0.41*(fract(52.982*fract(dot(gl_FragCoord.xy,vec2(0.06711,0.00584))))-0.5);
    float detail = 1.0 - 0.54 * smoothstep(0.53, 1.62, dot(span, span));
    float sliceDetail = 1.0 - 0.74 * smoothstep(0.035, 0.132, length(span) * stride);
    for (int i = 0; i < HN_CLOUD_STEPS; ++i) {
        if (i >= count || transmit < 0.018) break;
        // Break up separated slices along oblique cloud edges.
        float h = (float(i) + 0.5 + jitter) * stride;
        vec2 p = base + span * h;
        vec2 q = hnRollUV(p, h, time);
        float roll = hnNoise(q);
        float field = 0.56 * hnNoise(p) + 0.255 * roll + 0.0925;
        float threshold = hnCloudThreshold(h, cover);
        // Largest possible positive residual from the two finer bands.
        if (field + 0.144 < threshold - 0.049) continue;
        vec2 r = hnCloudLobe(q, h, roll);
        float lobe = hnNoise(r);
        field += (0.143 + 0.045 * sliceDetail) * (lobe - 0.5);
#if HN_CLOUD_STEPS >= 5
        if (!reflection) {
            // Bend the frayed edges around the parent lobe. Reduce fine
            // contrast where the oblique march can skip a whole detail cell.
            vec2 fine = hnCloudTurn * r + vec2(0.60 * h + 0.57 * lobe, -0.64 * h + 0.47 * roll);
            float tuft = hnNoise(fine);
            field += 0.099 * sliceDetail * (tuft - 0.5);
        }
#endif
        float density = smoothstep(-0.049, 0.111, field - threshold);
        if (density <= 0.0) continue;

        // Probe up the light ray at a coarser frequency than the visible
        // edge. Dense interiors absorb the beam while exposed wisps glow.
        float remaining = 1.0 - h;
        float h1 = h + 0.213 * remaining;
        vec2 p1 = p + lightStep * (0.213 * remaining);
        float field1 = 0.56 * hnNoise(p1) + 0.22;
#if HN_CLOUD_STEPS >= 7
        if (!reflection) {
            vec2 q1 = hnRollUV(p1, h1, time);
            float roll1 = hnNoise(q1);
            field1 += 0.255 * (roll1 - 0.5);
#if HN_CLOUD_STEPS >= 9
            // Spend the finest density octave on directional shading instead.
            field1 += 0.188 * (hnNoise(hnCloudLobe(q1, h1, roll1)) - 0.5);
#endif
        }
#endif
        float blocker = field1 - hnCloudThreshold(h1, cover);
        float depth = smoothstep(-0.058, 0.144, blocker);
        float exposure = smoothstep(-0.03, 0.125, field - threshold - blocker);
        float path = remaining * (1.0 + dot(lightStep, lightStep));
        float direct = exp(-path * (0.31 * density + 3.5 * depth)) * (0.74 + 0.75 * exposure);
        float fill = 0.277 + 0.59 * h + 0.32 * (1.0 - density) + 0.31 * (1.0 - depth);
        float intercept = 1.0 - exp(-opticalStep * density);
        scatter += transmit * intercept * vec2(direct, fill);
        transmit *= 1.0 - intercept;
    }
    // Carve wisps in the shoulders at cloud scale once per ray. These
    // frequencies would otherwise alias between consecutive march slices.
    // Use a fixed height in the moving bank so the wisps survive a pan.
#if HN_CLOUD_STEPS >= 7
    if (!reflection && transmit>0.009 && transmit<0.999) {
        vec2 uv=(base+span*0.36)*13.1;
        float curl=hnNoise(uv);
        vec2 plume=hnCloudTurn*uv+vec2(1.94,-1.35)*curl;
        float fibre=hnNoise(plume);
        float lace=hnNoise(hnCloudTurn*plume+vec2(fibre,-curl));
        float fringe=detail*(0.95*(curl-0.5)+1.27*(fibre-0.5)+0.78*(lace-0.5));
        float alpha=1.0-transmit;
        float torn=clamp(alpha+alpha*transmit*fringe,0.0,1.0);
        scatter*=torn/alpha;
        scatter*=1.0+vec2(0.36,0.19)*fringe*(0.25+transmit);
        scatter=min(scatter,vec2(1.48*torn));
        transmit=1.0-torn;
    }
#endif
    // A thin, stretched veil above the deck. Advect it with the bank origin
    // and composite behind the integrated cumulus, including on water.
    if (transmit > 0.018 && rain < 1.0) {
        vec2 high = base + 1.34 * span;
        vec2 shear = vec2(0.95 * high.x - 0.27 * high.y, 1.13 * high.x + 3.99 * high.y);
        float streak = hnNoise(shear*vec2(1.46,0.64));
        float broken = hnNoise(3.54 * shear + vec2(2.21,-1.97) * streak);
        float veil = 0.13 * (1.0 - rain) * smoothstep(cover + 0.052, cover + 0.338,
                                                     0.61 * streak + 0.39 * broken);
        scatter += transmit * veil * vec2(0.50, 0.95);
        transmit *= 1.0 - veil;
    }
    return vec3(1.0 - transmit, scatter);
}
#endif

vec3 hnSkyAboveBanks(vec3 ray, vec3 sun, float rain, float time, vec3 worldOrigin, bool reflection) {
    vec3 air = hnAir(ray, sun, rain);
    if (ray.y <= 0.0) return hnCurtain(air,ray,230.0,sun,rain,time,worldOrigin,reflection);

    float night = 1.0 - smoothstep(-0.22, -0.04, sun.y);
    float dusk = smoothstep(-0.20, 0.0, sun.y) * (1.0 - smoothstep(0.04, 0.41, sun.y));
    float mu = dot(ray, sun);
    float clear = 1.0 - rain;
    vec3 sky = air;
    #if HN_ECLIPSE > 0
        float covered=hnSolarCoverage()*smoothstep(0.0,0.16,sun.y);
        if(covered>0.85 && !reflection)
            sky+=hnStars(ray,time)*smoothstep(0.85,1.0,covered)*clear*0.57;
    #endif
    if (night > 0.0 && clear > 0.0 && ray.y>0.025) {
        sky += hnNightSky(ray,-sun,time,reflection)*night*clear*clear*smoothstep(0.025,0.32,ray.y);
    }
    float orbLimit=0.994;
    #if HN_ECLIPSE > 0
        // Keep the whole passing limb inside the fast angular reject, even
        // for the largest rounded square and a grazing partial transit.
        if(covered>0.0 && mu>0.0) orbLimit=0.970;
    #endif
    if (abs(mu) > orbLimit && clear > 0.0 && (!reflection || mu < 0.0)) {
        vec4 orb=hnOrb(ray,sun,mu,dusk);
        float extent=smoothstep(0.0,0.026,ray.y)*orb.a;
        vec3 extinction=exp(-hnAirMass(ray)*hnAbsorption);
        sky=mix(sky,air+orb.rgb*clear*clear*extinction,extent);
        #if HN_ECLIPSE > 0
            if(mu>0.0 && covered>0.0) {
                vec3 x=abs(sun.z)<0.999 ? normalize(vec3(sun.y,-sun.x,0.0)) :
                                           normalize(vec3(sun.z,0.0,-sun.x));
                vec2 q=vec2(dot(ray,x),dot(ray,cross(sun,x)))/(0.043*HN_ORB_SIZE);
                vec2 d=abs(q-vec2(hnSolarOffset(),0.0));
                float radius=length(d);
                #if HN_SKY_SHAPE == 1
                    vec2 side=d-(1.0-HN_BEVEL);
                    radius=length(max(side,0.0))+min(max(side.x,side.y),0.0)+1.0-HN_BEVEL;
                #endif
                float mask=(1.0-smoothstep(1.027,1.054,radius))*clear*smoothstep(0.0,0.08,covered);
                sky=mix(sky,0.105*air,mask);
                float fringe=abs(radius-1.045);
                float corona=exp(-fringe*22.0)+0.17*exp(-fringe*5.5);
                sky+=corona*vec3(1.5,1.13,0.83)*smoothstep(0.81,1.0,covered)*clear*(1.0-smoothstep(0.17,0.23,length(q)*0.043*HN_ORB_SIZE));
            }
        #endif
    }

#if HN_CLOUD_STEPS > 0
    if (ray.y <= 0.022) return hnCurtain(sky,ray,230.0,sun,rain,time,worldOrigin,reflection);
    // The high deck sees the setting sun for longer. Fade the beam
    // to zero before swapping the source direction to moonlight.
    vec3 lightDir = sun.y >= -0.118 ? sun : -sun;
    vec2 base = hnBankOrigin(worldOrigin.xz, time) + hnBankBase(ray, worldOrigin.y);
    vec3 cloud = hnCloudLayer(base, hnBankThickness(ray), lightDir, rain, time, reflection);
    if (cloud.x > 0.0) {
        float phase = hnPhase(dot(ray, lightDir), 0.68);
        vec3 beam = hnDirectLight(sun, rain);
        // Late light persists aloft after the ground turns to shade.
        beam += vec3(0.94, 0.285, 0.077) * dusk * clear * (1.0 - smoothstep(0.0, 0.16, sun.y));
        vec3 fill = hnSkyFill(sun, rain) * vec3(1.55, 1.38, 1.21);
        // Skylight on the underside receives some ground-bounced sunset.
        fill += vec3(0.205,0.044,0.017)*hnLateSun(sun)*clear*(0.35+0.65*max(mu,0.0));
        beam *= smoothstep(0.0, 0.088, abs(sun.y + 0.118));
        // At low angles the sun shines through the thinnest edges while
        // thicker cores keep their cooler skylight. No additive halo on air.
        float forwardEdge=4.0*cloud.x*(1.0-cloud.x)*smoothstep(0.51,0.995,mu)*clear;
        vec3 lit = cloud.z * fill + cloud.y * beam * (0.95 + 0.24 * phase);
        lit+=beam*forwardEdge*(0.074+0.27*hnLateSun(sun));
        float fade = smoothstep(0.022, 0.17, ray.y);
        float mist = 0.74 * exp2(-6.8 * ray.y);
        lit = mix(lit, air * cloud.x, mist);
        sky = sky * (1.0 - fade * cloud.x) + fade * lit;
    }
#endif
    return hnCurtain(sky,ray,230.0,sun,rain,time,worldOrigin,reflection);
}

// Start the deck, rain and mist at the same world point. Reflected rays
// begin at the continuous water surface, direct rays at the eye.
vec3 hnSky(vec3 ray, vec3 sun, float rain, float time, vec3 worldOrigin, bool reflection) {
    vec3 sky=hnSkyAboveBanks(ray,sun,rain,time,worldOrigin,reflection);
    #if HN_BIOME_AIR == 1
        float tau=hnBankDepth(ray,230.0,worldOrigin,time,rain,sun);
        if (tau>0.0) sky=mix(hnBankLight(ray,sun,rain,1.0),sky,exp(-tau));
    #endif
    return sky;
}

#endif
