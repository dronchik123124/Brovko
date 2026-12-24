// Headphones that could be from anybody: round cups and a wide band.
constant float PITCH = 0.1, YAW = -0.62, ZOOM = 1.08;
constant float2 SHIFT = float2(0, -0.08);

static Surface shape(float3 p) {
    float3 q = float3(abs(p.x) - 0.66, p.y + 0.3, p.z);
    Surface found = {disc(q.zyx, 0.37, 0.13, 0.07), WHITE};
    found = nearest(found, {disc((q - float3(0.12, 0, 0)).zyx, 0.23, 0.03, 0.02), GRAY});
    found = nearest(found, {ring((q + float3(0.2, 0, 0)).zyx, 0.245, 0.12), RUBBER});
    found = nearest(found, {disc((q + float3(0.12, 0, 0)).zyx, 0.2, 0.04, 0.01), CLOTH});

    float3 top = p - float3(0, 0.14, 0);
    float arch = top.y > 0 ? length(top.xy) : abs(p.x);
    float band = max(raised(abs(arch - 0.67) - 0.04, p.z, 0.13, 0.035), -0.32 - top.y);
    found = nearest(found, {band, WHITE});
    float pad = max(raised(abs(length(top.xy) - 0.6) - 0.05, p.z, 0.12, 0.045), 0.32 - top.y);
    return nearest(found, {pad, RUBBER});
}
