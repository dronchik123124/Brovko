// Takes the pictures: light goes from the camera back to the lamps and bounces a few times on its way.
// It comes last, after the studio and the device.

// A flat box of light. On something glossy it shows as a window with soft edges.
static float lamp(float3 direction, float3 place, float2 size, float edge) {
    float3 ahead = normalize(place), side = normalize(cross(float3(0, 1, 0.001), ahead)), up = cross(ahead, side);
    float near = dot(direction, ahead);
    if (near <= 0) return 0;
    float2 q = abs(float2(dot(direction, side), dot(direction, up)) / near) - size;
    return (1 - smoothstep(-edge, edge, q.x)) * (1 - smoothstep(-edge, edge, q.y));
}

// A black room with a large lamp above, a strip on each side for the edges, and a weak light from the camera.
static float3 room(float3 direction) {
    float3 light = 0.02;
    light += float3(4.6, 4.55, 4.45) * lamp(direction, float3(-0.75, 1.0, 0.75), float2(0.62, 0.5), 0.14);
    light += float3(3.0, 3.2, 3.6) * lamp(direction, float3(1.0, 0.15, -0.6), float2(0.22, 0.9), 0.12);
    light += float3(1.9, 1.95, 2.1) * lamp(direction, float3(-1.0, 0.0, -0.7), float2(0.2, 0.9), 0.12);
    light += 0.32 * lamp(direction, float3(0.3, 0.1, 1.0), float2(0.9, 0.7), 0.4);
    return light;
}

// Numbers that look random but cover everything evenly (Owen-scrambled Sobol points), so the pictures have no grain.
static uint mixed(uint x) {
    x ^= x >> 16; x *= 0x7feb352du;
    x ^= x >> 15; x *= 0x846ca68bu;
    return x ^ (x >> 16);
}

static uint scrambled(uint x, uint seed) {
    x = reverse_bits(x) + seed;
    x ^= x * 0x6c50b47cu; x ^= x * 0xb82f1e52u; x ^= x * 0xc7afe638u; x ^= x * 0x8d22f6e6u;
    return reverse_bits(x);
}

static float2 even(uint number, uint seed) {
    number = scrambled(number, mixed(seed));
    uint second = 0;
    for (uint rest = number, row = 1u << 31; rest; rest >>= 1, row ^= row >> 1) { if (rest & 1) second ^= row; }
    uint2 point = uint2(scrambled(reverse_bits(number), mixed(seed + 1)), scrambled(second, mixed(seed + 2)));
    return min(float2(point) * 0x1p-32, 0.999999);
}

// Turns a direction so that its z axis lies along the given one.
static float3 around(float3 axis, float3 local) {
    // Not at zero: on a flat side the smallest error would mirror every other ray, and that shows as grain
    float side = axis.z < -0.3 ? -1.0 : 1.0, a = -1.0 / (side + axis.z), b = axis.x * axis.y * a;
    return local.x * float3(1 + side * axis.x * axis.x * a, side * b, -side * axis.x)
        + local.y * float3(b, side + axis.y * axis.y * a, -axis.y) + local.z * axis;
}

struct Shot {
    uint width, height;
    uint first, count;
};

// The views lie side by side, and all of them are taken at once.
kernel void photograph(
    constant Shot &shot [[buffer(0)]], constant float *turns [[buffer(1)]], device float4 *film [[buffer(2)]],
    STAGE_ARGUMENTS, uint2 place [[thread_position_in_grid]], uint2 sheet [[threads_per_grid]]
) {
    uint2 at = uint2(place.x % shot.width, place.y);
    float2 size = float2(shot.width, shot.height);
    float yaw = YAW + turns[place.x / shot.width];
    // From the device to the camera: it turns around its own height, then leans towards us
    float3x3 spin = float3x3(float3(cos(yaw), 0, -sin(yaw)), float3(0, 1, 0), float3(sin(yaw), 0, cos(yaw)));
    float3x3 lean = float3x3(float3(1, 0, 0), float3(0, cos(PITCH), sin(PITCH)), float3(0, -sin(PITCH), cos(PITCH)));
    float3x3 out = lean * spin, in = transpose(out);
    // The same in every view, or the picture would tremble while it turns
    uint pixel = mixed(at.x + at.y * shot.width + 1);

    float4 sum = 0;
    for (uint number = shot.first; number < shot.first + shot.count; number++) {
        float2 spot = ((float2(at) + even(number, pixel)) / size * 2 - 1) * float2(size.x / size.y, -1) / ZOOM - SHIFT;
        const float distance = 9;
        float3 along = in * normalize(float3(spot, -distance)), from = in * float3(0, 0, distance);
        float3 light = 0, left = 1;
        bool isHit = false;

        for (uint bounce = 0; bounce < 5; bounce++) {
            Found found;
            if (!look(from, along, found, STAGE)) {
                if (bounce) light += left * room(out * along);
                break;
            }
            isHit = true;
            float3 up = dot(found.up, along) > 0 ? -found.up : found.up;
            Paint skin = paint(found.paint);
            // At first, every other ray goes to the gloss and the rest to the color under it. Later it is left to chance.
            bool isShared = !bounce && !skin.isMetal;
            float2 dice = even(isShared ? number / 2 : number, pixel + 16 * bounce + 4);

            // A tiny mirror somewhere on the rough surface
            float rough = skin.roughness * skin.roughness;
            float height = sqrt((1 - dice.x) / (1 + (rough * rough - 1) * dice.x)), flat = sqrt(max(1 - height * height, 0.0));
            float3 mirror = around(up, float3(flat * cos(2 * M_PI_F * dice.y), flat * sin(2 * M_PI_F * dice.y), height));
            float shine = pow(1 - saturate(-dot(along, mirror)), 5.0), gloss = 0.04 + 0.96 * shine;
            bool isMirror = skin.isMetal || (isShared ? number % 2 : even(number, pixel + 16 * bounce + 8).x < gloss);
            if (isShared) left = 2 * (isMirror ? gloss : 1 - gloss);

            if (isMirror) {
                along = reflect(along, mirror);
                if (dot(along, up) <= 0) break;
                if (skin.isMetal) left *= skin.color + (1 - skin.color) * shine;
            } else {
                float wide = sqrt(dice.x);
                along = around(up, float3(wide * cos(2 * M_PI_F * dice.y), wide * sin(2 * M_PI_F * dice.y), sqrt(1 - dice.x)));
                left *= skin.color;
            }
            from = found.place + up * 0.002;
        }
        if (isHit) sum += float4(min(light, 6.0), 1);
    }
    film[place.y * sheet.x + place.x] += sum;
}
