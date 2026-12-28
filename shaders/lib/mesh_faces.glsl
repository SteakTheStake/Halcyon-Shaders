// Timber and masonry share six low bits in their soil cells, in the order
// -X, +X, -Y, +Y, -Z, +Z. A present bit means the mesher supplied a face.
uint hnMeshFace(vec3 n) {
    int axis=abs(n.x)>0.99 ? 0 : (abs(n.y)>0.99 ? 1 : 2);
    return 1u<<uint(2*axis+(n[axis]>0.0 ? 1 : 0));
}
