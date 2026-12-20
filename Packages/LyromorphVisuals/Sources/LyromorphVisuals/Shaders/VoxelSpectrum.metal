#include <metal_stdlib>
using namespace metal;

struct VoxelSpectrumUniformsMetal {
    float2 viewportSize;
    float time;
    float bass;
    uint columns;
    uint rows;
    float onset;
    float padding;
    float4 primary;
    float4 accent;
    float4 highlight;
    float4 bands[8];
};

struct VoxelVertexOut {
    float4 position [[position]];
    float4 color;
    float2 localUV;
};

static float sampleBand(constant VoxelSpectrumUniformsMetal &u, uint index) {
    uint clamped = min(index, 31u);
    return u.bands[clamped / 4u][clamped % 4u];
}

vertex VoxelVertexOut voxelSpectrumVertex(
    uint vertexID [[vertex_id]],
    uint instanceID [[instance_id]],
    constant VoxelSpectrumUniformsMetal &u [[buffer(0)]]
) {
    const float2 quad[6] = {
        float2(-0.5, -0.5), float2(0.5, -0.5), float2(-0.5, 0.5),
        float2(-0.5, 0.5),  float2(0.5, -0.5), float2(0.5, 0.5)
    };
    uint cols = max(1u, u.columns);
    uint rows = max(1u, u.rows);
    uint col = instanceID % cols;
    uint row = instanceID / cols;

    float uFrac = (float(col) + 0.5) / float(cols);
    float vFrac = (float(row) + 0.5) / float(rows);

    uint bandIdx = min(31u, uint(uFrac * 32.0));
    float energy = sampleBand(u, bandIdx);
    float rowWave = 0.72 + 0.28 * sin(u.time * 0.9 + float(row) * 0.45 - float(col) * 0.14);
    float cellHeight = clamp((0.08 + energy * 0.92) * rowWave * (1.0 - vFrac * 0.45), 0.04, 1.0);

    float ndcX = mix(-0.92, 0.92, uFrac);
    float depthY = mix(-0.88, -0.05, vFrac);
    float scaleX = (1.6 / float(cols)) * 0.74;
    float scaleY = (0.28 / float(max(1u, rows / 2u))) * (0.4 + cellHeight * 2.4);

    float2 corner = quad[vertexID];
    float2 pos = float2(ndcX + corner.x * scaleX, depthY + (corner.y + 0.5) * scaleY);

    float3 tint = mix(u.primary.rgb, u.accent.rgb, vFrac);
    tint = mix(tint, u.highlight.rgb, clamp(energy * 0.7 + u.onset * 0.25, 0.0, 1.0));
    float alpha = clamp((0.18 + energy * 0.62) * (1.0 - vFrac * 0.52), 0.06, 0.88);

    VoxelVertexOut out;
    out.position = float4(pos, 0.0, 1.0);
    out.color = float4(tint, alpha);
    out.localUV = corner + 0.5;
    return out;
}

fragment float4 voxelSpectrumFragment(VoxelVertexOut in [[stage_in]]) {
    float edgeX = smoothstep(0.0, 0.12, in.localUV.x) * smoothstep(1.0, 0.88, in.localUV.x);
    float edgeY = smoothstep(0.0, 0.1, in.localUV.y) * smoothstep(1.0, 0.85, in.localUV.y);
    float lit = 0.72 + 0.28 * in.localUV.y;
    return float4(in.color.rgb * lit, in.color.a * edgeX * edgeY);
}
