Texture2D atlas : register(t0, space2);
SamplerState filtering : register(s0, space2);
float4 shade(float2 uv : TEXCOORD0) : SV_Target {
    return atlas.Sample(filtering, uv);
}
