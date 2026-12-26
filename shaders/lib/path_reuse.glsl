// Experimental replay RIS. A stream element stores the chosen unit-square
// sample, normalized reservoir weight and represented proposal count. Target
// values are always recomputed by walking the current receiver's entire path.
// A nonzero floor retains support even when all previous draws missed.
uniform sampler2D colortex14;

bool hnValidStream(vec4 r) {
    return all(greaterThanEqual(r.xy,vec2(0))) && all(lessThan(r.xy,vec2(1))) &&
           r.z>0.0 && r.z<=512.0 && r.w>=1.0 && r.w<=9.0;
}

void hnMergePath(vec3 start,vec4 material,vec4 proposal,float roll,
                 inout vec4 state,inout vec4 estimate,inout float chosenTarget) {
    float trust;
    vec3 rgb=hnPathRadiance(start,material,proposal.xy,trust);
    float target=0.06+hnLuma(rgb);
    // A fresh uniform sample has PDF=1 in canonical coordinates. A reused
    // stream represents W*M draws. Limit M before merging correlated streams.
    float count=min(4.0,proposal.w);
    float mass=proposal.z*count;
    float weight=target*mass;
    // Integrate over the selection roll for display. Each possible winner's
    // probability cancels its target in the normalized estimator. The seed
    // still needs random selection for a correctly weighted future replay.
    estimate+=vec4(rgb*mass,trust*count);
    state.z+=weight;
    state.w+=count;
    if(roll*state.z<weight) {
        state.xy=proposal.xy;
        chosenTarget=target;
    }
}
