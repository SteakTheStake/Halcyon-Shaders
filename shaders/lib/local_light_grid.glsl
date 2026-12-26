// The occupancy origin moves in single blocks. Emitter bins use an
// eight-block world grid so turning or crossing a block keeps bin ownership.
const ivec3 hnBinSize = ivec3(8,4,8);
const ivec3 hnBinOrigin = ivec3(4,2,4);
const ivec3 hnOccupancyOrigin = ivec3(32,16,32);
const ivec3 hnOccupancySize = ivec3(64,32,64);
