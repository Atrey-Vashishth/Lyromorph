#include <metal_stdlib>
using namespace metal;

struct VertexOut { float4 position [[position]]; float2 uv; };
struct AmbientUniforms {
    float2 viewportSize;
    float time;
    float bass;
    float rms;
    float4 colors[4];
};

vertex VertexOut ambientVertex(uint vertexID [[vertex_id]]) {
    const float2 positions[3] = { float2(-1, -1), float2(3, -1), float2(-1, 3) };
    VertexOut out;
    out.position = float4(positions[vertexID], 0, 1);
    out.uv = positions[vertexID] * 0.5 + 0.5;
    return out;
}

fragment float4 ambientFragment(VertexOut in [[stage_in]], constant AmbientUniforms &u [[buffer(0)]]) {
    float2 uv = in.uv;
    float t = u.time * 0.09;
    float2 p1 = float2(0.28 + sin(t) * 0.12, 0.35 + cos(t * 0.8) * 0.12);
    float2 p2 = float2(0.72 + cos(t * 0.7) * 0.14, 0.65 + sin(t * 0.6) * 0.14);
    float2 p3 = float2(0.52 + sin(t * 0.5 + 2.0) * 0.18, 0.28 + cos(t * 0.9) * 0.1);
    float a = exp(-length(uv - p1) * (3.5 - u.bass * 0.5));
    float b = exp(-length(uv - p2) * 3.8);
    float c = exp(-length(uv - p3) * 4.2);
    float3 color = u.colors[3].rgb * 0.3;
    color += u.colors[0].rgb * a * (0.55 + u.rms * 0.25);
    color += u.colors[1].rgb * b * 0.52;
    color += u.colors[2].rgb * c * 0.38;
    return float4(color, 1);
}
