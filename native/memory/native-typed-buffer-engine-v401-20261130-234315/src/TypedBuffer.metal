#include <metal_stdlib>
using namespace metal;

kernel void transform(
    texture_buffer<uint,access::read> source [[texture(0)]],
    texture_buffer<uint,access::write> destination [[texture(1)]],
    constant uint2 &params [[buffer(0)]],
    uint tid [[thread_position_in_grid]]
) {

    if(tid>=512)
        return;

    uint index=params.x+tid;

    uint4 data=source.read(index);

    destination.write(
        data ^ uint4(params.y),
        index
    );
}
