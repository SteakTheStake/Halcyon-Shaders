#ifndef HN_VOID_GLSL
#define HN_VOID_GLSL

#include "/lib/orbit.glsl"

// Exact distance to the projected silhouette. Each pair of opposite edges
// of the inner box contributes two sides of the projected hexagon.
// p lies in the image plane, v is the unit vector toward the observer.
float hnLimb(vec3 p, vec3 v) {
#if HN_SKY_SHAPE == 1
    vec3 span = sqrt(1.0 - v * v);
    vec3 side = cross(p, v);
    vec3 d = (abs(side) - hnCore * (v.yzx + v.zxy)) / span;
    vec3 along = (p + sign(side) * hnCore * v * (v.yzx - v.zxy)) / span;
    vec3 past = max(abs(along) - hnCore * span, vec3(0.0));
    vec3 dsq = d * d + past * past;
    float inside = max(d.x, max(d.y, d.z));
    float outside = sqrt(min(dsq.x, min(dsq.y, dsq.z)));
    return (inside < 0.0 ? inside : outside) - hnEdge;
#else
    return length(p) - 1.0;
#endif
}

// The angular footprint of the silhouette is known before this runs.
// Start at the front of the bounding box, then converge on the bevel
// by intersecting successive tangent planes. Flat faces already match.
vec3 hnSurface(vec3 p, vec3 v) {
#if HN_SKY_SHAPE == 1
    vec3 t = (vec3(1.0) - p) / v;
    vec3 q = p + v * min(t.x, min(t.y, t.z));
    for (int i = 0; i < 5; ++i) {
        vec3 outward = q - clamp(q, vec3(-hnCore), vec3(hnCore));
        float r = length(outward);
        float stepLen = r * (r - hnEdge) / max(dot(v, outward), 0.002);
        q -= v * clamp(stepLen, 0.0, 0.46);
    }
    return q;
#else
    return p + v * sqrt(max(1.0 - dot(p, p), 0.0));
#endif
}

#if HN_ORBIT == 1
// Sheared streamers behind the ring system. Each moving cell carries one
// resolved knot plus a longer tail. Conserve its area under minification.
vec3 hnStarStream(vec2 plane,float time,float pixel) {
    float x=plane.x;
    float y=plane.y+1.68-0.065*x*x+0.31*sin(0.87*x+0.6);
    float reach=(1.0-smoothstep(3.8,5.6,abs(x)))*(1.0-smoothstep(0.36,0.74,abs(y)));
    if(reach<=0.0) return vec3(0.0);
    float phase=mod(time,180.0)/180.0;
    float veil=hnNoise(vec2(1.1*x+0.47*sin(6.2831853*phase),4.2*y));
    float wire=y+0.12*sin(1.74*x+0.7)+0.21*(veil-0.5);
    float knots=hnNoise(vec2(4.5*x,21.0*wire)+2.2*veil);
    vec3 tint=mix(vec3(0.38,0.52,0.75),vec3(0.81,0.76,0.65),knots);
    vec3 dust=tint*veil*knots*(0.017*exp2(-12.0*y*y)+0.040*exp2(-37.0*abs(wire)));
    for(int j=0;j<2;j++) {
        float k=float(j);
        vec2 uv=vec2(x,k==0.0 ? y : wire)*(5.0+3.0*k)+vec2(64.0*phase*(1.0+k),7.3*k);
        vec2 cell=floor(uv);
        cell.x=mod(cell.x,64.0);
        float seed=hnHash(cell);
        vec2 delta=fract(uv)-vec2(0.34+0.30*seed,0.18+0.64*hnHash(cell+1.51));
        float width=0.009+0.036*seed*seed;
        float variance=width*width+0.25*pixel*pixel*(25.0+39.0*k);
        float knot=exp2(-dot(delta,delta)/variance)*(width*width/variance);
        float tail=exp2(-abs(delta.x)*14.0-abs(delta.y)*57.0)
                  *(1.0-smoothstep(0.21,0.33,abs(delta.x)));
        float strength=exp2(-24.0*(k==0.0 ? y*y : wire*wire));
        float power=seed*seed*seed;
        dust+=mix(tint,vec3(0.83,0.92,1.0),seed)*(knot+0.016*tail)*strength*(0.04+2.9*power*power);
    }
    return dust*reach;
}

#if HN_END_COMPANIONS == 1
// A close satellite dips across the disk, then behind it. The third
// component is signed depth in the same orthographic frame as the giant.
vec3 hnTransit(float time) {
    float a=mod(time,120.0)*(6.28318530718/120.0);
    // Align the long axis with the same slant as the gas giant's sun so
    // the satellite also casts a shadow when viewed from the side.
    return vec3(2.52,-1.66,0.0)*sin(a)+vec3(0.30,0.45,2.97)*cos(a);
}
#endif
#endif

vec3 hnGas(vec3 q, vec3 v, vec3 sun, float time, float w) {
    vec3 normal = normalize(q - clamp(q, vec3(-hnCore), vec3(hnCore)));
    float facing = clamp(dot(normal, v), 0.0, 1.0);
    // The high cloud deck curves away from the sun even above a flat face.
    vec3 deck = normalize(mix(normal,normalize(q),0.79));
    float direct = dot(deck, sun);

    // Advect only the cloud texture. The geometric silhouette stays fixed.
    vec2 uv = vec2(q.x - 0.46 * q.z, q.y);
    // Closed drift cycle across the frameTimeCounter wrap.
    float phase = time*(6.28318530718/3600.0);
    float lane = 0.86*sin(11.0*phase);
    vec2 vortex = (uv-vec2(-0.49+0.045*sin(phase*9.0),0.26))*vec2(4.9,8.2);
    float radius = length(vortex);
    float twist = exp2(-radius*radius*0.62)*(3.7+0.5*sin(23.0*phase));
    vec2 turn = mat2(cos(twist),sin(twist),-sin(twist),cos(twist))*vortex;
    uv += (turn-vortex)/vec2(4.9,8.2);
    float swirl = hnNoise(uv * vec2(2.8, 7.0) + vec2(lane, 4.6));
    float storm = hnNoise(uv * vec2(5.1, 14.0) - vec2(lane, 2.7 * swirl));
    float streak = hnNoise(uv * vec2(12.0, 48.0) + vec2(lane, 3.1 * storm));
    float lat = uv.y + 0.105 * (swirl - 0.5) + 0.042 * (storm - 0.5);
    float stripes = 0.51 + 0.24 * sin(lat * 18.0 + 1.6)
                   + 0.13 * sin(lat * 46.0) + 0.17 * (streak - 0.5)
                   + 0.07 * sin(lat * 113.0) * exp2(-3600.0 * w * w);
    vec3 cloud = mix(vec3(0.095,0.145,0.174),vec3(0.74,0.79,0.77),clamp(stripes,0.0,1.0));
    float warm = (1.0 - smoothstep(0.055, 0.11, abs(lat - 0.25)))
               + 0.74 * (1.0 - smoothstep(0.014, 0.069, abs(lat + 0.38)));
    cloud = mix(cloud,vec3(0.60,0.412,0.293)*(0.52+stripes),0.68*warm);
    // Shear wisps along the wind belts. The polar face needs its own
    // projection or every trace there collapses into a single stripe.
    vec2 sheet = mix(uv, q.xz * vec2(0.8,0.62), abs(normal.y));
    vec2 drift = vec2(0.51 * lane, 0.0);
    float curl = hnNoise(sheet * vec2(6.1, 19.0) - drift + vec2(2.8 * swirl, storm));
    sheet.y += 0.078 * (curl - 0.5) + 0.044 * (swirl - 0.5);
    float vapor = hnNoise(sheet * vec2(23.0, 87.0) + drift + curl);
    float haze = hnNoise(sheet * vec2(51.0, 157.0) - drift + 1.7 * vapor);
    float detail = exp2(-6200.0*w*w*(1.0+0.63*twist*twist));
    float fluff = mix(curl, 0.57 * vapor + 0.43 * haze, 0.86 * detail);
    cloud *= (0.82 + 0.34 * storm) * (0.69 + 0.62 * fluff);
    cloud = mix(cloud,vec3(0.84,0.94,1.0),0.28 * smoothstep(0.58,0.84,fluff));

    float eye = exp2(-radius*radius*21.0);
    float wall = exp2(-18.0*(radius-0.48)*(radius-0.48));
    float high = hnNoise(sheet*vec2(14.0,36.0)+vec2(-2.3*lane,vapor*1.7));
    float tendrils = smoothstep(0.35,0.81,high*0.55+fluff*0.45);
    vec3 lower = mix(vec3(0.12,0.084,0.065),vec3(0.80,0.65,0.51),clamp(stripes,0.0,1.0));
    lower *= (0.56 + 0.88*fluff)*(0.79+0.48*storm);
    // Darker, ragged vortex core beneath a bright collar of high clouds.
    float polar=smoothstep(0.34,0.93,abs(lat));
    cloud=mix(lower,cloud,0.21+0.40*polar+0.24*tendrils);
    cloud=mix(cloud,vec3(0.87,0.78,0.67),0.29*tendrils+0.55*wall*high);
    float fold=1.0-smoothstep(0.012,0.088,abs(high+0.24*(vapor-0.5)-0.51));
    cloud*=1.0-0.29*fold*detail;
    cloud=mix(cloud,vec3(0.34,0.127,0.068)*(0.51+0.83*vapor),eye);

    // The ring shadow follows the same plane and radii as the visible rings.
    float shade = 1.0;
    if (q.y < 0.0 && direct > 0.0) {
        float r = hnOrbit(q.xz - sun.xz * (q.y / sun.y));
        shade -= 0.76 * hnRings(r, max(0.018, w)).a;
    }
    float lit=smoothstep(-0.09,0.15,direct);
    float beam=max(direct,0.0);
    // A shallow path into the cloud deck loses contrast near the limb.
    float slant=1.0-facing;
    vec3 irradiance=vec3(0.007,0.011,0.021)+lit*shade*(0.048+1.28*beam);
    vec3 color=cloud*irradiance;
    color=mix(color,vec3(0.25,0.31,0.40)*irradiance,0.52*slant*slant);
    #if HN_PLANET_LIGHTNING == 1
        // Slow, spatially confined sheet lightning beneath the upper deck.
        float event = time/12.0;
        float age = fract(event);
        vec2 location = vec2(0.42,0.0)+(hnHash(vec2(floor(event),7.0))-0.5)*vec2(0.25,0.81);
        vec2 delta = (uv-location)*vec2(5.3,9.1);
        float pulse = smoothstep(0.0,0.034,age)*(1.0-smoothstep(0.034,0.17,age));
        float vein = exp2(-92.0*abs(delta.x+0.32*(vapor-0.5)+0.19*delta.y));
        color += vec3(0.12,0.42,1.28)*pulse*exp2(-2.6*dot(delta,delta))
               *(0.20+0.68*tendrils+vein)*(1.0-lit);
    #endif
    return color;
}

// All cube faces share the same cell density. Keep stars clear of cell
// borders, so the change of projection at face boundaries is invisible.
vec3 hnStars(vec2 uv, float size, float pixel) {
    vec2 cell = uv * size;
    vec2 id = floor(cell);
    float seed = hnHash(id);
    if (seed < 0.942) return vec3(0.0);
    vec2 center = vec2(hnHash(id + 18.71), hnHash(id - 3.94));
    vec2 d = fract(cell) - (0.21 + 0.58 * center);
    float power = (seed - 0.942) / 0.058;
    power *= power;
    float sigma = 0.011 + 0.022 * power;
    float area = sigma * sigma;
    float footprint = size * pixel;
    float variance = area + 0.21 * footprint * footprint;
    float r2 = dot(d, d);
    float point = exp2(-r2 / variance) * (area / variance);
    float halo=exp2(-r2*240.0)*power*power*0.034;
    vec3 tint=mix(vec3(0.67,0.80,1.0),vec3(1.0,0.87,0.71),center.y);
    return tint*(point+halo)*(0.23+3.75*power*power);
}

vec3 hnDeepSky(vec3 ray, float pixel) {
    // Two continuous projections break up the dust lane without a longitude seam.
    vec2 a = ray.xy + ray.z * vec2(-0.47, 0.64);
    vec2 b = ray.zy + ray.x * vec2(0.76, 0.35);
    float broad = hnNoise(a * 3.1 + 13.7);
    float haze = hnNoise(b * 7.5 + broad * 1.9);
    float dust = hnNoise(a * 17.0 + haze * 2.3);
    float filament = hnNoise(b * 40.0 + dust * 1.1);
    float belt = dot(ray, vec3(0.31, 0.88, -0.36)) + 0.31 * (broad - 0.5);
    // A broken galactic band crosses the horizon obliquely. Dust hides
    // both the distant stellar population and the diffuse light behind it.
    float veil=exp2(-(11.0+29.0*broad)*belt*belt);
    float ridge=belt+0.14*(haze-0.5)+0.082*(dust-0.5)+0.029*(filament-0.5);
    float core=exp2(-185.0*ridge*ridge);
    float extinction=1.0-0.91*core*smoothstep(0.29,0.68,dust+0.26*(filament-0.5));
    float knots=hnNoise(a*85.0+vec2(dust,filament)*1.21);
    float strands=exp2(-86.0*abs(abs(ridge)-0.064+0.038*(knots-0.5)));
    float glow=veil*(0.15+0.85*haze)*(0.35+0.65*filament);
    vec3 tint=mix(vec3(0.017,0.026,0.045),vec3(0.053,0.046,0.038),core*dust);
    vec3 sky=vec3(0.00055,0.00105,0.0030)+tint*extinction
            *(glow+strands*knots+0.032*broad);
    vec3 face = abs(ray);
    float divisor = max(face.x, max(face.y, face.z));
    vec2 st;
    if (face.x == divisor) st = ray.zy / divisor + vec2(3.0 * sign(ray.x), 0.0);
    else if (face.y == divisor) st = ray.xz / divisor + vec2(6.0 * sign(ray.y), 0.0);
    else st = ray.xy / divisor + vec2(9.0 * sign(ray.z), 0.0);
    sky+=hnStars(st,48.0,pixel/divisor);
    sky+=extinction*(0.19+0.96*veil)*hnStars(st+8.0,126.0,pixel/divisor);
    return sky;
}

// Project small bodies into their own tangent planes so their apparent size
// and bevel survive changes to the gas giant's size and the camera FOV.
#if HN_END_COMPANIONS == 1
vec3 hnCompanion(vec3 sky, vec2 xy, float width, bool moon, float time) {
    if (dot(xy,xy)>3.61) return sky;
    const vec3 view = normalize(vec3(0.52,0.33,1.0));
    const vec3 east = normalize(vec3(1.0,0.0,-0.52));
    const vec3 north = cross(view,east);
    vec3 p = east*xy.x+north*xy.y;
    float d = hnLimb(p,view);
    float w = clamp(width,0.002,0.3);
    float cover = 1.0-smoothstep(-w,w,d);
    float light = clamp(0.62-0.41*xy.x+0.3*xy.y,0.0,1.0);
    if (!moon) sky+=vec3(0.037,0.106,0.225)*light*exp2(-21.0*max(d,0.0))
                  *(1.0-smoothstep(2.4,3.6,dot(xy,xy)));
    if (cover<=0.0) return sky;
    vec3 q = hnSurface(p,view);
    vec3 n = normalize(mix(q-clamp(q,vec3(-hnCore),vec3(hnCore)),q,0.68));
    vec2 uv = vec2(q.x-0.71*q.z,q.y+0.24*q.z);
    float terrainDetail = hnNoise(uv*31.0);
    float ridges = hnNoise(uv*9.2+0.37*terrainDetail);
    float shelf = hnNoise(uv*2.45+0.37*ridges+0.09*terrainDetail);
    vec3 surface=vec3(0.45,0.417,0.386)*(0.44+0.56*ridges);
    if (moon) {
        // Shallow bowls and raised rims are most legible across the terminator.
        // Keep each complete profile within one cell and filter the tiny moon.
        vec2 cell=uv*4.0;
        vec2 id=floor(cell);
        vec2 center=vec2(hnHash(id+3.7),hnHash(id-4.1));
        vec2 delta=fract(cell)-(0.38+0.24*center);
        float r=length(delta)/(0.12+0.13*center.x);
        float detail=1.0-smoothstep(0.045,0.16,w);
        float rim=exp2(-38.0*(r-0.91)*(r-0.91))*detail;
        float bowl=(1.0-smoothstep(0.12,0.94,r))*detail;
        n=normalize(n+(east*delta.x+north*delta.y)*(0.92*rim-1.64*bowl));
        surface*=1.0+0.24*rim-0.31*bowl;
    } else {
        float land = smoothstep(0.48-w,0.51+w,shelf+0.27*(ridges-0.5));
        vec3 terrain=mix(vec3(0.059,0.102,0.069),vec3(0.37,0.27,0.165),smoothstep(0.4,0.75,ridges));
        surface=mix(vec3(0.013,0.049,0.093),terrain,land);
        float wind = 0.48*sin(time*0.015707963);
        vec2 deckUV = uv*vec2(5.5,12.0)+vec2(wind,2.6*shelf);
        float clouds = 0.63*hnNoise(deckUV)+0.37*hnNoise(3.6*deckUV+ridges);
        float ice = smoothstep(0.84,1.06,abs(q.y)+0.35*(ridges-0.62));
        surface = mix(surface,vec3(0.95,0.96,1.0),max(ice*0.72,smoothstep(0.52,0.86,clouds)));
    }
    // Rotate the giant's sun vector from its tilted plane back to the sky.
    float day=max(0.0,dot(n,normalize(-0.918*east+0.348*north+0.06*view)));
    vec3 body=surface*(vec3(0.013,0.017,0.025)+1.16*day);
    if (!moon) {
        float slant=1.0-clamp(dot(n,view),0.0,1.0);
        body=mix(body,vec3(0.055,0.129,0.22)*day,0.56*slant*slant);
        body+=vec3(0.090,0.235,0.48)*light*light*exp2(-12.0*abs(d));
    }
    return mix(sky,body,cover);
}
#endif

#if HN_BLACK_HOLE == 1
#include "/lib/accretion.glsl"
#endif
vec3 hnVoid(vec3 ray, float time, float pixel) {
#if HN_BLACK_HOLE == 1
    const vec3 lens = normalize(vec3(0.83,0.57,0.45));
    if (dot(ray,lens)>0.78) return hnBlackHole(ray,lens,time,pixel);
#endif
    vec3 sky = hnDeepSky(ray, pixel);
    #if HN_ORBIT == 1
    vec3 axis = hnGiantAxis(time);
    #else
    const vec3 axis = normalize(vec3(-1.0, 0.52, -0.25));
    #endif
    float alignment = dot(ray, axis);
    if (alignment < 0.48) return sky;

    vec3 right = normalize(cross(axis, vec3(0.0, 1.0, 0.0)));
    vec2 screen = vec2(dot(ray, right), dot(ray, cross(right, axis)));
    vec2 tangent = screen/alignment;
    #if HN_COMET == 1
        float age = fract(time/90.0);
        vec2 tail = tangent-vec2(-0.31-0.24*age,0.26-0.11*age);
        tail.y -= tail.x*(0.27+0.44*tail.x);
        float fade = smoothstep(0.0,0.11,age)*(1.0-smoothstep(0.79,1.0,age));
        float spread = 0.0018+0.039*max(0.0,tail.x)+0.38*pixel;
        float plume = exp2(-abs(tail.y)/spread)*exp2(-max(tail.x*29.0,-tail.x*450.0));
        float nucleus = exp2(-dot(tail,tail)/(0.000009+pixel*pixel));
        sky+=fade*(vec3(0.113,0.175,0.238)*plume+vec3(2.6,3.1,3.65)*nucleus);
    #endif
    #if HN_END_COMPANIONS == 1
        vec2 solar = tangent-vec2(-0.71,0.22);
        float separation = length(solar);
        sky += vec3(1.0,0.85,0.68)*(0.35*exp2(-81.0*separation)
            + 6.5*(1.0-smoothstep(0.004-pixel,0.004+pixel,separation)));
        sky = hnCompanion(sky,(tangent-vec2(-0.645,0.085))/0.012,pixel/0.012,true,time);
        sky = hnCompanion(sky,(tangent-vec2(-0.55,0.075))/0.055,pixel/0.055,false,time);
    #endif
    float scale = 4.78 / (alignment * HN_PLANET_SIZE);
    vec2 plane = mat2(0.97589745, -0.21822962, 0.21822962, 0.97589745) * screen * scale;
    float w = max(0.0001, pixel * scale);
    #if HN_ORBIT == 1
        sky+=hnStarStream(plane,time,w)*smoothstep(0.48,0.64,alignment);
        #if HN_END_COMPANIONS == 1
            vec3 transit=hnTransit(time);
            vec2 moonUV=(plane-transit.xy)/0.143;
            if(transit.z<=0.0) sky=hnCompanion(sky,moonUV,w/0.143,true,time);
        #endif
    #endif
    if (abs(plane.x) > 3.34 || abs(plane.y) > 2.65) return sky;

    const float slope = 0.39;
    const float rise = sqrt(1.0 - slope * slope);
    const vec3 front = normalize(vec3(0.43, 0.0, 1.0));
    const vec3 side = vec3(front.z, 0.0, -front.x);
    const vec3 pole = vec3(0.0, 1.0, 0.0);
    const vec3 v = rise * front + slope * pole;
    const vec3 up = rise * pole - slope * front;
    const vec3 sun = normalize(-0.82 * side + 0.54 * up + 0.06 * v);

    vec3 p = plane.x * side + plane.y * up;
    float limb = hnLimb(p, v);
    float exposure=smoothstep(-0.21,0.91,dot(p,sun));
    float outer = max(limb, 0.0);
    vec3 scatter=mix(vec3(0.009,0.017,0.031),vec3(0.71,0.64,0.55),exposure);
    sky+=scatter*exposure*0.092*exp2(-28.0*outer);
    float coverage = 1.0 - smoothstep(-w, w, limb);
    vec3 body = vec3(0.0);
    if (coverage > 0.0) {
        vec3 q=hnSurface(p,v);
        body=hnGas(q,v,sun,time,w);
        #if HN_ORBIT == 1 && HN_END_COMPANIONS == 1
            vec3 toMoon=side*transit.x+up*transit.y+v*transit.z-q;
            float gap=length(cross(toMoon,sun));
            if(dot(toMoon,sun)>0.0) body*=0.31+0.69*smoothstep(0.09,0.19,gap);
        #endif
    }
    vec3 color = mix(sky, body, coverage);
    // The visible scattering layer is thin. Broaden it as the footprint
    // grows while conserving its integrated brightness in a distant view.
    float width=0.015+0.65*w;
    color+=scatter*(0.035+0.43*exposure)*exp2(-abs(limb)/width)*(0.015/width);

    if (plane.y < 0.0 || coverage < 1.0) {
        vec3 ring = side * plane.x - front * (plane.y / slope);
        float r = hnOrbit(ring.xz);
        if (r > 1.25 && r < 2.38) {
            float aa = w * mix(1.0, 1.0 / slope, abs(plane.y) / (slope * length(ring)));
            vec4 bands = hnRings(r, aa);
            vec3 lightPlane = (ring - sun * dot(ring, sun)) * sign(sun);
            float shadow = hnLimb(lightPlane, abs(sun));
            float light = mix(1.0, smoothstep(-0.09, 0.08, shadow), step(dot(ring, sun), 0.0));
            // Grazing sunlight picks out the far edge. The opposite arc
            // receives only dim planetshine inside the giant's shadow.
            float incidence=clamp(0.5+0.5*dot(normalize(ring),sun),0.0,1.0);
            bands.rgb*=mix(vec3(0.021,0.032,0.052),vec3(0.67+0.56*incidence),light);
            float visible = plane.y < 0.0 ? 1.0 : 1.0 - coverage;
            color += (bands.rgb - bands.a * color) * visible;
        }
    }
    #if HN_ORBIT == 1 && HN_END_COMPANIONS == 1
        if(transit.z>0.0) color=hnCompanion(color,moonUV,w/0.143,true,time);
    #endif
    return color;
}
#endif

