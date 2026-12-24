// A box with a large and a small cone.
constant float PITCH = 0.16, YAW = -0.55, ZOOM = 0.98;
constant float2 SHIFT = float2(0, 0);

// Hollows a bowl out of the front and puts a cap into it.
static Surface cone(Surface found, float3 p, float radius) {
    const float away = radius * 1.05;
    float bowl = ball(p - float3(0, 0, away), length(float2(away, radius)));
    if (carve(found.distance, bowl, 0.01) > found.distance + 1e-4) found = {carve(found.distance, bowl, 0.01), CONE};
    found = nearest(found, {ring(p, radius * 1.04, radius * 0.1), GRAY});
    return nearest(found, {ball(p + float3(0, 0, radius * 0.38), radius * 0.36), STEEL});
}

static Surface shape(float3 p) {
    Surface found = {box(p, float3(0.52, 0.82, 0.42), 0.12), WHITE};
    found = cone(found, p - float3(0, -0.25, 0.42), 0.34);
    return cone(found, p - float3(0, 0.44, 0.42), 0.17);
}
