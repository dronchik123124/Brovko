// Simple shapes to build a device from. Its file says how it stands (PITCH, YAW, ZOOM, SHIFT) and has a function `shape`.

// How far a point is from the nearest surface, and how that surface is painted.
struct Surface {
    float distance;
    int paint;
};

// The flat ones lie across the z axis.

static float ball(float3 p, float radius) { return length(p) - radius; }

static float egg(float3 p, float3 radii) {
    float near = length(p / radii);
    return near * (near - 1) / max(length(p / (radii * radii)), 1e-4);
}

static float box(float3 p, float3 half_size, float corner) {
    float3 q = abs(p) - half_size + corner;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - corner;
}

static float stick(float3 p, float3 from, float3 to, float start, float end) {
    float3 way = to - from;
    float part = clamp(dot(p - from, way) / dot(way, way), 0.0, 1.0);
    return length(p - from - way * part) - mix(start, end, part);
}

// Pulls a flat outline into a body with soft edges.
static float raised(float outline, float z, float half_height, float edge) {
    float2 q = float2(outline, abs(z) - half_height) + edge;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - edge;
}

static float disc(float3 p, float radius, float half_height, float edge) {
    return raised(length(p.xy) - radius, p.z, half_height, edge);
}

static float plate(float3 p, float2 half_size, float corner, float half_height, float edge) {
    float2 q = abs(p.xy) - half_size + corner;
    return raised(length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner, p.z, half_height, edge);
}

static float ring(float3 p, float radius, float thickness) {
    return length(float2(length(p.xy) - radius, p.z)) - thickness;
}

static float join(float a, float b, float softness) {
    float near = max(softness - abs(a - b), 0.0) / softness;
    return min(a, b) - near * near * softness * 0.25;
}

static float carve(float body, float hole, float softness) { return -join(-body, hole, softness); }

static Surface nearest(Surface a, Surface b) { return a.distance < b.distance ? a : b; }

static float2 turned(float2 p, float angle) {
    float s = sin(angle), c = cos(angle);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}

static Surface shape(float3 p);

static float3 straight(float3 p) {
    const float2 e = float2(1, -1) * 0.0008;
    return normalize(
        e.xyy * shape(p + e.xyy).distance + e.yyx * shape(p + e.yyx).distance
        + e.yxy * shape(p + e.yxy).distance + e.xxx * shape(p + e.xxx).distance);
}

#define STAGE_ARGUMENTS device const float *nothing [[buffer(3)]]
#define STAGE nothing

// Everything stands inside a ball, and a ray that misses it hits nothing.
static bool look(float3 from, float3 along, thread Found &found, device const float *) {
    const float reach = 1.75;
    float middle = -dot(from, along), miss = dot(from, from) - middle * middle;
    if (miss > reach * reach) return false;
    float half_way = sqrt(reach * reach - miss), end = middle + half_way;
    float gone = max(middle - half_way, 0.0);
    for (int step = 0; step < 220 && gone < end; step++) {
        float3 p = from + along * gone;
        float left = shape(p).distance;
        if (left < 0.0005) {
            found = {p, straight(p), shape(p).paint};
            return true;
        }
        gone += left * 0.85;
    }
    return false;
}
