// Lies on the table, its buttons away from us.
constant float PITCH = 0.8, YAW = -0.5, ZOOM = 1.16;
constant float2 SHIFT = float2(0, 0);

static Surface shape(float3 p) {
    float outline = plate(p.xzy, float2(0.46, 0.76), 0.44, 0.24, 0.05);
    float dome = egg(p - float3(0, -0.24, 0.08), float3(0.66, 0.54, 1.05));
    float body = -join(-outline, -dome, 0.1);
    body = carve(body, box(p - float3(0, 0.25, -0.5), float3(0.014, 0.2, 0.36), 0.005), 0.01);
    body = carve(body, plate((p - float3(0, 0.25, -0.36)).xzy, float2(0.085, 0.19), 0.08, 0.16, 0.01), 0.02);
    Surface found = {body, p.y < -0.14 ? GRAY : WHITE};
    return nearest(found, {disc((p - float3(0, 0.12, -0.36)).zyx, 0.15, 0.055, 0.03), RUBBER});
}
