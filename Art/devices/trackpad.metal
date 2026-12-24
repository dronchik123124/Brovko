// A sheet of glass on a thin metal plate. The pointer on it tells it from an empty tile.
constant float PITCH = 0.78, YAW = -0.42, ZOOM = 1.04;
constant float2 SHIFT = float2(0, 0);

constant float2 POINTER[] = {{0, 0}, {0, 0.72}, {0.165, 0.565}, {0.275, 0.83}, {0.4, 0.775}, {0.29, 0.52}, {0.51, 0.51}};

static float outline(float2 p, constant float2 *corners, int count) {
    float near = 1e3;
    bool is_inside = false;
    for (int i = 0; i < count; i++) {
        float2 a = corners[i], b = corners[(i + 1) % count], side = b - a;
        near = min(near, length(p - a - side * saturate(dot(p - a, side) / dot(side, side))));
        if ((a.y > p.y) != (b.y > p.y) && p.x < a.x + side.x * (p.y - a.y) / side.y) is_inside = !is_inside;
    }
    return is_inside ? -near : near;
}

static Surface shape(float3 p) {
    Surface found = {plate(p.xzy, float2(0.95, 0.7), 0.14, 0.05, 0.02), SILVER};
    found = nearest(found, {plate((p - float3(0, 0.05, 0)).xzy, float2(0.93, 0.68), 0.12, 0.012, 0.008), WHITE});
    // Turned back by about as much as the plate, so that at rest it points where every pointer does
    float2 q = turned(p.xz, -0.3) + float2(0.2, 0.4);
    return nearest(found, {raised(outline(q, POINTER, 7) - 0.02, p.y - 0.07, 0.03, 0.015), BLACK});
}
