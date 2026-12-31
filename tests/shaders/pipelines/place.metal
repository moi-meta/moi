#include <metal_stdlib>
using namespace metal;
struct Input { float2 xy [[attribute(0)]]; float2 uv [[attribute(1)]]; };
struct Vertex { float4 position [[position]]; float2 uv [[user(locn0)]]; };
vertex Vertex place(Input v [[stage_in]], constant float4 &offset [[buffer(0)]]) {
    return { float4(v.xy + offset.xy, 0, 1), v.uv };
}
