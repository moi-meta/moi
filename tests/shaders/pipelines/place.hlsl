cbuffer Scene : register(b0, space1) { float4 offset; };
struct Vertex { float4 position : SV_Position; float2 uv : TEXCOORD0; };
Vertex place(float2 position : TEXCOORD0, float2 uv : TEXCOORD1) {
    Vertex v;
    v.position = float4(position + offset.xy, 0, 1);
    v.uv = uv;
    return v;
}
