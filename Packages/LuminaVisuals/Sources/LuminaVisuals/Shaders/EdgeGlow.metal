#include <metal_stdlib>
using namespace metal;

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

struct EdgeGlowUniformsMetal {
    float2 viewportSize;
    float time;
    float thickness;
    float intensity;
    float audioReactivity;
    float bass;
    float onsetPulse;
    float rms;
    uint animationStyle;
    uint colorCount;
    float cornerRadius;
    float4 colors[4];
};

vertex VertexOut edgeGlowVertex(uint vertexID [[vertex_id]]) {
    const float2 positions[3] = { float2(-1, -1), float2(3, -1), float2(-1, 3) };
    VertexOut out;
    out.position = float4(positions[vertexID], 0, 1);
    out.uv = positions[vertexID] * 0.5 + 0.5;
    return out;
}

float roundedBoxDistance(float2 point, float2 bounds, float radius) {
    float2 q = abs(point) - bounds + radius;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

fragment float4 edgeGlowFragment(VertexOut in [[stage_in]], constant EdgeGlowUniformsMetal &u [[buffer(0)]]) {
    float2 point = (in.uv - 0.5) * u.viewportSize;
    float2 bounds = u.viewportSize * 0.5 - 3.0;
    float distance = abs(roundedBoxDistance(point, bounds, u.cornerRadius));
    float reactive = u.audioReactivity * (u.bass * 12.0 + u.onsetPulse * 8.0);
    float width = 3.0 + u.thickness * 24.0 + reactive;
    float core = exp(-distance / max(1.0, width * 0.24));
    float bloom = exp(-distance / max(2.0, width)) * 0.48;
    float phase = (in.uv.x + in.uv.y) * 2.0;
    float breathing = 1.0;
    if (u.animationStyle == 1) {
        breathing = 0.72 + 0.28 * sin(u.time * 1.6);
    } else if (u.animationStyle == 2) {
        phase += sin(u.time * 1.2 + in.uv.y * 8.0) * 0.35;
    } else if (u.animationStyle == 3) {
        phase += sin(u.time * 0.45 + in.uv.x * 5.0) * 0.6;
        breathing = 0.85 + 0.15 * sin(u.time * 0.8 + in.uv.y * 4.0);
    }
    phase += u.time * (0.16 + u.bass * u.audioReactivity * 0.5);
    float colorPosition = fract(phase) * float(max(1u, u.colorCount) - 1u);
    uint first = min(uint(floor(colorPosition)), u.colorCount - 1u);
    uint second = min(first + 1u, u.colorCount - 1u);
    float4 color = mix(u.colors[first], u.colors[second], fract(colorPosition));
    float alpha = clamp((core + bloom) * u.intensity * breathing, 0.0, 1.0);
    return float4(color.rgb * (0.8 + u.rms * 0.35), alpha * color.a);
}
