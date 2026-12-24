// A device made of triangles. Its description says how it stands and which paint each material gets.

#define STAGE_ARGUMENTS raytracing::primitive_acceleration_structure mesh [[buffer(3)]], \
    device const packed_float3 *ups [[buffer(4)]], device const uint *materials [[buffer(5)]]
#define STAGE mesh, ups, materials

static bool look(
    float3 from, float3 along, thread Found &found,
    raytracing::primitive_acceleration_structure mesh, device const packed_float3 *ups, device const uint *materials
) {
    raytracing::intersector<raytracing::triangle_data> seeker;
    seeker.assume_geometry_type(raytracing::geometry_type::triangle);
    auto hit = seeker.intersect(raytracing::ray(from, along, 0.0002), mesh);
    if (hit.type == raytracing::intersection_type::none) return false;
    float2 part = hit.triangle_barycentric_coord;
    device const packed_float3 *corners = ups + hit.primitive_id * 3;
    float3 up = corners[0] * (1 - part.x - part.y) + corners[1] * part.x + corners[2] * part.y;
    found = {from + along * hit.distance, normalize(up), PAINTS[materials[hit.primitive_id]]};
    return true;
}
