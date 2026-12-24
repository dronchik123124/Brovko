// Two grips, two sticks, a cross and four buttons.
constant float PITCH = 0.14, YAW = -0.42, ZOOM = 1.02;
constant float2 SHIFT = float2(0, 0.08);

static Surface stickOn(Surface found, float3 p) {
    found = nearest(found, {ring(p, 0.155, 0.022), GRAY});
    return nearest(found, {carve(disc(p - float3(0, 0, 0.1), 0.13, 0.035, 0.03), ball(p - float3(0, 0, 0.4), 0.29), 0.02), BLACK});
}

static Surface shape(float3 p) {
    float3 q = float3(abs(p.x), p.yz);
    float body = box(q - float3(0, 0.1, 0), float3(0.84, 0.42, 0.17), 0.17);
    body = join(body, stick(q, float3(0.7, 0.0, -0.06), float3(0.86, -0.62, -0.02), 0.2, 0.17), 0.16);
    Surface found = {body, WHITE};
    found = nearest(found, {box(q - float3(0.58, 0.49, -0.05), float3(0.2, 0.06, 0.1), 0.055), GRAY});

    const float front = 0.17;
    found = stickOn(found, p - float3(-0.3, -0.09, front));
    found = stickOn(found, p - float3(0.3, -0.09, front));
    float3 cross = p - float3(-0.6, 0.2, front);
    float pad = min(box(cross, float3(0.13, 0.043, 0.035), 0.015), box(cross, float3(0.043, 0.13, 0.035), 0.015));
    found = nearest(found, {pad, BLACK});
    float3 four = p - float3(0.6, 0.2, front);
    found = nearest(found, {egg(four - float3(0, 0.1, 0), float3(0.05, 0.05, 0.04)), YELLOW});
    found = nearest(found, {egg(four - float3(0, -0.1, 0), float3(0.05, 0.05, 0.04)), GREEN});
    found = nearest(found, {egg(four - float3(0.1, 0, 0), float3(0.05, 0.05, 0.04)), RED});
    return nearest(found, {egg(four - float3(-0.1, 0, 0), float3(0.05, 0.05, 0.04)), BLUE});
}
