// Share the neutral atlas tests between shading, tessellation and cutouts.
// Both 127 and 128 are valid encodings of a flat normal's RG midpoint.
bool hnLabNormal(vec4 mapped) {
    return any(notEqual(mapped.rgb,vec3(0.0))) &&
           (mapped.a<0.998 || mapped.b<0.998 ||
            any(greaterThan(abs(mapped.rg-0.5),vec2(0.002))));
}
bool hnLabSpec(vec4 surface) {
    return any(greaterThan(surface.rgb,vec3(0.0))) ||
           (surface.a>0.0 && surface.a<0.998);
}

// Evaluate the whole flower card together on the caster and visible passes.
bool hnLabNeutralAt(sampler2D normalMap,sampler2D finishMap,vec2 midpoint) {
    return !hnLabNormal(textureLod(normalMap,midpoint,0.0)) &&
           !hnLabSpec(textureLod(finishMap,midpoint,0.0));
}
// One pigment and LabPBR sample per virtual texel on dense terrain tiles.
// Atlas gradients always come from the original coordinates. Quantizing
// derivatives across an edge would generate alternating bands of coarse mips.
vec2 hnStyleTexel(vec2 uv,vec2 mid,vec2 halfTile,vec2 res) {
    #if defined HN_STYLE && HN_STYLE == 0
        vec2 span=2.0*halfTile;
        if(any(lessThanEqual(span,vec2(0.0))) || any(greaterThan(abs(uv-mid),halfTile+1e-6))) return uv;
        vec2 count=clamp(round(span*res),vec2(1),vec2(16));
        vec2 cell=clamp(floor(((uv-mid)+halfTile)*count/span),vec2(0),count-1.0);
        return mid-halfTile+span*(cell+0.5)/count;
    #else
        return uv;
    #endif
}
