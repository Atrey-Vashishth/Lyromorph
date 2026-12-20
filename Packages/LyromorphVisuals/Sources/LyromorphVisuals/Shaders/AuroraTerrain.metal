#include <metal_stdlib>
using namespace metal;

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

struct AuroraTerrainUniformsMetal {
    float2 viewportSize;
    float time;
    float bass;
    float mid;
    float treble;
    float rms;
    float onset;
    float4 primary;
    float4 accent;
    float4 background;
};

vertex VertexOut auroraTerrainVertex(uint vertexID [[vertex_id]]) {
    const float2 positions[3] = { float2(-1, -1), float2(3, -1), float2(-1, 3) };
    VertexOut out;
    out.position = float4(positions[vertexID], 0, 1);
    out.uv = positions[vertexID] * 0.5 + 0.5;
    return out;
}

static float auroraHash(float2 p) {
    return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453123);
}

static float auroraNoise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = auroraHash(i);
    float b = auroraHash(i + float2(1.0, 0.0));
    float c = auroraHash(i + float2(0.0, 1.0));
    float d = auroraHash(i + float2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

fragment float4 auroraTerrainFragment(
    VertexOut in [[stage_in]],
    constant AuroraTerrainUniformsMetal &u [[buffer(0)]]
) {
    float aspect = max(0.01, u.viewportSize.x / max(1.0, u.viewportSize.y));
    float2 uv = in.uv;
    float2 p = float2((uv.x - 0.5) * aspect, uv.y);

    float t = u.time * 0.25;
    float wave1 = sin(p.x * 2.2 + t) * 0.14 + auroraNoise(float2(p.x * 1.8 + t * 0.5, t * 0.4)) * (0.18 + u.bass * 0.22);
    float wave2 = cos(p.x * 3.1 - t * 0.8) * 0.1 + auroraNoise(float2(p.x * 2.7 - t * 0.4, 2.0 + t * 0.3)) * (0.15 + u.mid * 0.18);

    float band1 = exp(-pow((uv.y - (0.38 + wave1)) * 5.2, 2.0));
    float band2 = exp(-pow((uv.y - (0.56 + wave2)) * 6.0, 2.0));
    float horizon = smoothstep(0.0, 0.35, 1.0 - uv.y) * (0.15 + u.rms * 0.3);

    float3 col = u.background.rgb * 0.55;
    col += u.primary.rgb * (band1 * (0.48 + u.bass * 0.35) + horizon * 0.35);
    col += u.accent.rgb * (band2 * (0.36 + u.treble * 0.32 + u.onset * 0.2));

    float vignette = 1.0 - smoothstep(0.35, 1.05, length((uv - 0.5) * float2(1.1, 1.0)));
    col *= 0.45 + 0.55 * vignette;
    return float4(clamp(col, 0.0, 1.0), 1.0);
}
