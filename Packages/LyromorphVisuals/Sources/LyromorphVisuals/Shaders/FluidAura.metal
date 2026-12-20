#include <metal_stdlib>
using namespace metal;

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

struct FluidAuraUniformsMetal {
    float2 viewportSize;
    float time;
    float bass;
    float mid;
    float rms;
    float onset;
    float padding;
};

vertex VertexOut fluidAuraVertex(uint vertexID [[vertex_id]]) {
    const float2 positions[3] = { float2(-1, -1), float2(3, -1), float2(-1, 3) };
    VertexOut out;
    out.position = float4(positions[vertexID], 0, 1);
    out.uv = positions[vertexID] * 0.5 + 0.5;
    return out;
}

fragment float4 fluidAuraFragment(VertexOut in [[stage_in]], constant FluidAuraUniformsMetal &u [[buffer(0)]]) {
    float aspect = max(0.01, u.viewportSize.x / max(1.0, u.viewportSize.y));
    float2 p = (in.uv - 0.5) * float2(aspect, 1.0);
    float dist = length(p);
    float angle = atan2(p.y, p.x);
    float angularMask = smoothstep(0.0, 0.18, dist);
    float wave = (sin(angle * 3.0 + u.time * 0.7) * (0.04 + u.bass * 0.08)
                + cos(angle * 5.0 - u.time * 0.45) * (0.02 + u.mid * 0.05)) * angularMask;
    float ring = exp(-pow((dist - (0.31 + wave + u.onset * 0.04)) * 5.2, 2.0));
    float core = exp(-dist * dist * (4.0 - u.rms * 1.2));
    float luma = clamp(core * 0.34 + ring * (0.38 + u.bass * 0.25), 0.0, 0.85);
    return float4(float3(luma), 1.0);
}
