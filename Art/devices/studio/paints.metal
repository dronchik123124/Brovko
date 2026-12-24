// What the devices are painted with. scripts/devices.swift puts the parts of a picture together in this order:
// paints, the device and the way to see it (shapes for our own ones, mesh for those that somebody else made), camera.

#include <metal_stdlib>
#include <metal_raytracing>
using namespace metal;

// A point of the device that a ray of light has met.
struct Found {
    float3 place;
    float3 up;
    int paint;
};

enum { WHITE, GRAY, BLACK, SILVER, STEEL, CLOTH, RUBBER, CONE, TIP, NET, GREEN, RED, BLUE, YELLOW };

struct Paint {
    float3 color;
    float roughness;
    bool isMetal;
};

static Paint paint(int name) {
    switch (name) {
    case WHITE: return {float3(0.88, 0.88, 0.89), 0.16, false};
    case GRAY: return {float3(0.36, 0.37, 0.39), 0.4, false};
    case BLACK: return {float3(0.022, 0.022, 0.025), 0.3, false};
    case SILVER: return {float3(0.80, 0.81, 0.83), 0.38, true};
    case STEEL: return {float3(0.86, 0.87, 0.89), 0.18, true};
    case CLOTH: return {float3(0.27, 0.275, 0.29), 0.9, false};
    case RUBBER: return {float3(0.055, 0.056, 0.062), 0.55, false};
    case CONE: return {float3(0.10, 0.10, 0.11), 0.45, false};
    case TIP: return {float3(0.80, 0.81, 0.83), 0.55, false};
    case NET: return {float3(0.075, 0.075, 0.08), 0.5, false};
    case GREEN: return {float3(0.10, 0.62, 0.24), 0.3, false};
    case RED: return {float3(0.80, 0.12, 0.10), 0.3, false};
    case BLUE: return {float3(0.09, 0.30, 0.85), 0.3, false};
    default: return {float3(0.90, 0.62, 0.06), 0.3, false};
    }
}
