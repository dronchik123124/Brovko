// Lies on the table and is seen from above.
constant float PITCH = 0.74, YAW = -0.3, ZOOM = 0.98;
constant float2 SHIFT = float2(0, 0);

static Surface shape(float3 p) {
    Surface found = {plate(p.xzy, float2(1.2, 0.5), 0.1, 0.045, 0.02), SILVER};
    const float2 step = float2(0.192, 0.188);
    float row = clamp(round(p.z / step.y), -2.0, 2.0);
    float2 spot = float2(p.x, p.z - row * step.y);
    float half_width = step.x / 2;
    // The last row has a long key in the middle
    if (row == 2 && abs(p.x) < step.x * 3) half_width = step.x * 3;
    else spot.x -= (clamp(floor(p.x / step.x), -6.0, 5.0) + 0.5) * step.x;
    float key = plate(float3(spot, p.y - 0.06), float2(half_width, step.y / 2) - 0.016, 0.03, 0.03, 0.012);
    return nearest(found, {key, WHITE});
}
