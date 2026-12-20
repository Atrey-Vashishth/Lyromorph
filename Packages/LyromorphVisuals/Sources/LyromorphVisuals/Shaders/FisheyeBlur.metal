#include <metal_stdlib>
using namespace metal;

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

struct FisheyeBlurUniformsMetal {
    float4 quadRect;    // (centerX, centerY, halfW, halfH) in NDC
    float2 texelSize;
    float blurRadius;
    uint sampleCount;
    float4 tint;
};

vertex VertexOut fisheyeBlurVertex(
    uint vertexID [[vertex_id]],
    constant FisheyeBlurUniformsMetal &u [[buffer(0)]]
) {
    const float2 corners[6] = {
        float2(-1.0, -1.0), float2(1.0, -1.0), float2(-1.0, 1.0),
        float2(-1.0,  1.0), float2(1.0, -1.0), float2(1.0,  1.0)
    };
    const float2 uvs[6] = {
        float2(0.0, 1.0), float2(1.0, 1.0), float2(0.0, 0.0),
        float2(0.0, 0.0), float2(1.0, 1.0), float2(1.0, 0.0)
    };
    float2 c = corners[vertexID];
    VertexOut out;
    out.position = float4(u.quadRect.xy + c * u.quadRect.zw, 0.0, 1.0);
    out.uv = uvs[vertexID];
    return out;
}

fragment float4 fisheyeBlurFragment(
    VertexOut in [[stage_in]],
    texture2d<float> source [[texture(0)]],
    sampler texSampler [[sampler(0)]],
    constant FisheyeBlurUniformsMetal &u [[buffer(0)]]
) {
    uint count = clamp(u.sampleCount, 1u, 12u);
    float radius = max(0.0, u.blurRadius);
    if (radius < 0.001 || count <= 1u) {
        return source.sample(texSampler, in.uv) * u.tint;
    }

    float4 sum = float4(0.0);
    for (uint i = 0; i < count; i++) {
        float fi = float(i);
        float angle = fi * 2.3999632; // golden angle for uniform disc coverage
        float ring = sqrt((fi + 0.5) / float(count));
        float2 offset = float2(cos(angle), sin(angle)) * u.texelSize * radius * ring;
        sum += source.sample(texSampler, clamp(in.uv + offset, float2(0.0), float2(1.0)));
    }
    return (sum / float(count)) * u.tint;
}
