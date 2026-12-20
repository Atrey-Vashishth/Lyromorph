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
    float speed;
    float safeAreaTop;
    float topExclusionWidth;
    float safeAreaPadding;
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

float safeEdgeDistance(float2 point, float2 viewportSize, float cornerRadius, float safeTop, float exclusionWidth) {
    float2 halfSize = viewportSize * 0.5 - 3.0;
    if (safeTop > 0.0 && exclusionWidth <= 0.0) {
        // Safe-area fallback when notch width is unavailable: lower top edge below unsafe inset.
        float topShift = safeTop * 0.5;
        float2 adjustedPoint = point + float2(0.0, topShift);
        float2 adjustedBounds = float2(halfSize.x, max(4.0, halfSize.y - topShift));
        return abs(roundedBoxDistance(adjustedPoint, adjustedBounds, min(cornerRadius, adjustedBounds.y)));
    }
    float outerDist = roundedBoxDistance(point, halfSize, cornerRadius);
    if (safeTop > 0.0 && exclusionWidth > 0.0) {
        // Carve out top-center camera housing notch using public safe-area auxiliary measurements.
        float2 notchHalf = float2(exclusionWidth * 0.5 + 4.0, safeTop * 0.5 + 2.0);
        float2 notchCenter = float2(0.0, halfSize.y - notchHalf.y + 4.0);
        float notchDist = roundedBoxDistance(point - notchCenter, notchHalf, min(14.0, notchHalf.y));
        float combined = max(outerDist, -notchDist);
        return abs(combined);
    }
    return abs(outerDist);
}

fragment float4 edgeGlowFragment(VertexOut in [[stage_in]], constant EdgeGlowUniformsMetal &u [[buffer(0)]]) {
    float2 point = (in.uv - 0.5) * u.viewportSize;
    float distance = safeEdgeDistance(point, u.viewportSize, u.cornerRadius, u.safeAreaTop, u.topExclusionWidth);
    float reactive = u.audioReactivity * (u.bass * 12.0 + u.onsetPulse * 8.0);
    float width = 3.0 + u.thickness * 24.0 + reactive;
    float core = exp(-distance / max(1.0, width * 0.24));
    float bloom = exp(-distance / max(2.0, width)) * 0.48;
    float t = u.time * u.speed;
    float phase = (in.uv.x + in.uv.y) * 2.0;
    float breathing = 1.0;
    if (u.animationStyle == 1) {
        breathing = 0.72 + 0.28 * sin(t * 1.6);
    } else if (u.animationStyle == 2) {
        phase += sin(t * 1.2 + in.uv.y * 8.0) * 0.35;
    } else if (u.animationStyle == 3) {
        phase += sin(t * 0.45 + in.uv.x * 5.0) * 0.6;
        breathing = 0.85 + 0.15 * sin(t * 0.8 + in.uv.y * 4.0);
    }
    phase += t * (0.16 + u.bass * u.audioReactivity * 0.5);
    float colorPosition = fract(phase) * float(max(1u, u.colorCount) - 1u);
    uint first = min(uint(floor(colorPosition)), u.colorCount - 1u);
    uint second = min(first + 1u, u.colorCount - 1u);
    float4 color = mix(u.colors[first], u.colors[second], fract(colorPosition));
    float alpha = clamp((core + bloom) * u.intensity * breathing, 0.0, 1.0);
    return float4(color.rgb * (0.8 + u.rms * 0.35), alpha * color.a);
}
