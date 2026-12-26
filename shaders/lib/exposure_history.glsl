// Exponential smoothing in EV space keeps adaptation independent of refresh
// rate. Shorter darkening allows a sudden bright view to settle quickly.
float hnAdaptExposure(float target, float prior, float frameSeconds, bool reset) {
    if (isnan(target) || isinf(target)) target = 0.0;
    target = clamp(target, -1.25, 1.0);
    if (reset || isnan(prior) || isinf(prior) || prior < -1.251 || prior > 1.001)
        return target;
    if (isnan(frameSeconds) || isinf(frameSeconds)) return target;
    float halfLife = target < prior ? 0.23 : 0.65;
    // Treat a stalled frame as at most one eighth of a second. A camera cut
    // gets its own reset, so a long pause never creates a large transient.
    float stepSeconds = clamp(frameSeconds, 0.0, 0.125);
    return mix(target, prior, exp2(-stepSeconds / halfLife));
}
