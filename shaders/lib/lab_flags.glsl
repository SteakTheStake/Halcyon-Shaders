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
