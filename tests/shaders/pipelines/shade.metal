#include <metal_stdlib>
using namespace metal;
struct Vertex { float4 position [[position]]; float2 uv [[user(locn0)]]; };
fragment float4 shade(Vertex v [[stage_in]], texture2d<float> atlas [[texture(0)]],
                      sampler filtering [[sampler(0)]]) {
    return atlas.sample(filtering, v.uv);
}
