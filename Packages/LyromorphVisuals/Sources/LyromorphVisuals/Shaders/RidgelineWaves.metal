#include <metal_stdlib>
using namespace metal;

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

struct RidgelineWavesUniformsMetal {
    float2 viewportSize;
    float time;
    float bass;
    float rms;
    uint ridgeCount;
    float2 padding;
    float4 strokeColor;
    float4 bands[8];
};

vertex VertexOut ridgelineWavesVertex(uint vertexID [[vertex_id]]) {
    const float2 positions[3] = { float2(-1, -1), float2(3, -1), float2(-1, 3) };
    VertexOut out;
    out.position = float4(positions[vertexID], 0, 1);
    out.uv = positions[vertexID] * 0.5 + 0.5;
    return out;
}

static float ridgeSampleBand(constant RidgelineWavesUniformsMetal &u, float t) {
    float scaled = clamp(t, 0.0, 1.0) * 31.0;
    uint idx0 = uint(floor(scaled));
    uint idx1 = min(31u, idx0 + 1u);
    float frac = scaled - float(idx0);
    float b0 = u.bands[idx0 / 4u][idx0 % 4u];
    float b1 = u.bands[idx1 / 4u][idx1 % 4u];
    return mix(b0, b1, frac);
}

fragment float4 ridgelineWavesFragment(
    VertexOut in [[stage_in]],
    constant RidgelineWavesUniformsMetal &u [[buffer(0)]]
) {
    float2 uv = in.uv;
    float3 col = float3(0.0);
    uint count = clamp(u.ridgeCount, 1u, 16u);
    float centerEnv = exp(-pow((uv.x - 0.5) * 3.1, 2.0));

    for (uint i = 0; i < count; i++) {
        float fi = float(i);
        float base = 0.14 + fi * (0.64 / float(max(1u, count - 1u)));
        float band = ridgeSampleBand(u, abs(uv.x - 0.5) * 1.85);
        float wave = sin(uv.x * 16.0 + fi * 1.3 + u.time * 0.85) * 0.012
                   + cos(uv.x * 29.0 - fi * 0.9 - u.time * 0.5) * 0.006;
        float ridgeY = base + (band * (0.06 + u.bass * 0.08) + abs(wave)) * (0.35 + centerEnv * 0.95);
        float d = abs(uv.y - ridgeY);
        float line = smoothstep(0.0065, 0.0012, d);
        float depthFade = 0.25 + 0.75 * (1.0 - fi / float(count));
        col += u.strokeColor.rgb * line * depthFade * (0.65 + u.rms * 0.35);
    }

    return float4(clamp(col, 0.0, 1.0), 1.0);
}
