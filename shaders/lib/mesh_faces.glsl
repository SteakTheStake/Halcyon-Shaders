// Masonry uses six of the otherwise empty low bits of its soil cell to
// distinguish a continuous wall from adjacent blocks on a stepped ledge.
uint hnMasonryFace(vec3 n) {
    int axis=abs(n.x)>0.99 ? 0 : (abs(n.y)>0.99 ? 1 : 2);
    return 1u<<uint(2*axis+(n[axis]>0.0 ? 1 : 0));
}
