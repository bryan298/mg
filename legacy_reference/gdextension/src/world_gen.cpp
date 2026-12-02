#include "world_gen.h"

#include <godot_cpp/variant/utility_functions.hpp>
#include <godot_cpp/classes/object.hpp>
#include <cmath>

using namespace godot;

WorldGenCpp::WorldGenCpp() {}
WorldGenCpp::~WorldGenCpp() {}

// ════════════════════════════════════════════════════════════
//  BUILD HEIGHT GRID — O(w*h) calls a get_height, loop en C++
// ════════════════════════════════════════════════════════════

PackedFloat32Array WorldGenCpp::build_height_grid(
    Object *world,
    float world_size_doubled,
    float grid_res
) {
    int w = (int)(world_size_doubled / grid_res) + 2; // +2 margen interpolación
    int h = w;
    int total = w * h;

    PackedFloat32Array grid;
    grid.resize(total);
    float *data = grid.ptrw();

    for (int gz = 0; gz < h; gz++) {
        for (int gx = 0; gx < w; gx++) {
            float wx = (float)gx * grid_res;
            float wz = (float)gz * grid_res;
            Variant result = world->call("get_height", wx, wz);
            data[gz * w + gx] = (float)(double)result;
        }
    }

    return grid;
}

// ════════════════════════════════════════════════════════════
//  BUILD WATER GRID — O(w*h) calls a _is_water, loop en C++
// ════════════════════════════════════════════════════════════

PackedInt32Array WorldGenCpp::build_water_grid(
    Object *world,
    float world_size_doubled,
    float grid_res
) {
    int w = (int)(world_size_doubled / grid_res) + 1;
    int h = w;
    int total = w * h;

    PackedInt32Array grid;
    grid.resize(total);
    int32_t *data = grid.ptrw();

    for (int gz = 0; gz < h; gz++) {
        for (int gx = 0; gx < w; gx++) {
            float wx = (float)gx * grid_res;
            float wz = (float)gz * grid_res;
            Variant result = world->call("_is_water", wx, wz);
            data[gz * w + gx] = (bool)result ? 1 : 0;
        }
    }

    return grid;
}

// ════════════════════════════════════════════════════════════
//  GENERATE TERRAIN CHUNKS — loop pesado de vértices en C++
//  Llama get_height() y _get_ground_color() del world
// ════════════════════════════════════════════════════════════

Array WorldGenCpp::generate_terrain_chunks(
    Object *world,
    float world_size_doubled,
    int chunk_count,
    int chunk_res
) {
    float chunk_size = world_size_doubled / (float)chunk_count;
    float step = chunk_size / (float)chunk_res;
    Array result;

    for (int cx = 0; cx < chunk_count; cx++) {
        for (int cz = 0; cz < chunk_count; cz++) {
            float origin_x = (float)cx * chunk_size;
            float origin_z = (float)cz * chunk_size;

            PackedVector3Array vertices;
            PackedVector3Array normals;
            PackedColorArray colors;
            bool has_land = false;

            // Reservar memoria estimada (6 vértices por quad, chunk_res^2 quads)
            int max_verts = chunk_res * chunk_res * 6;
            vertices.resize(max_verts);
            normals.resize(max_verts);
            colors.resize(max_verts);

            Vector3 *v_ptr = vertices.ptrw();
            Vector3 *n_ptr = normals.ptrw();
            Color *c_ptr = colors.ptrw();
            int vert_count = 0;

            for (int gx = 0; gx < chunk_res; gx++) {
                for (int gz = 0; gz < chunk_res; gz++) {
                    float x0 = origin_x + (float)gx * step;
                    float z0 = origin_z + (float)gz * step;
                    float x1 = x0 + step;
                    float z1 = z0 + step;

                    // Get heights
                    float h0 = (float)(double)world->call("get_height", x0, z0);
                    float h1 = (float)(double)world->call("get_height", x1, z0);
                    float h2 = (float)(double)world->call("get_height", x0, z1);
                    float h3 = (float)(double)world->call("get_height", x1, z1);

                    // Skip underwater
                    if (h0 < 0.0f && h1 < 0.0f && h2 < 0.0f && h3 < 0.0f) {
                        continue;
                    }

                    has_land = true;

                    // Positions
                    Vector3 p0(x0, h0, z0);
                    Vector3 p1(x1, h1, z0);
                    Vector3 p2(x0, h2, z1);
                    Vector3 p3(x1, h3, z1);

                    // Colors
                    Color col0 = (Color)world->call("_get_ground_color", x0, z0);
                    Color col1 = (Color)world->call("_get_ground_color", x1, z0);
                    Color col2 = (Color)world->call("_get_ground_color", x0, z1);
                    Color col3 = (Color)world->call("_get_ground_color", x1, z1);

                    // Triangle 1: p0, p1, p2
                    Vector3 n1 = (p1 - p0).cross(p2 - p0).normalized();
                    n_ptr[vert_count] = n1; c_ptr[vert_count] = col0; v_ptr[vert_count] = p0; vert_count++;
                    n_ptr[vert_count] = n1; c_ptr[vert_count] = col1; v_ptr[vert_count] = p1; vert_count++;
                    n_ptr[vert_count] = n1; c_ptr[vert_count] = col2; v_ptr[vert_count] = p2; vert_count++;

                    // Triangle 2: p1, p3, p2
                    Vector3 n2 = (p3 - p1).cross(p2 - p1).normalized();
                    n_ptr[vert_count] = n2; c_ptr[vert_count] = col1; v_ptr[vert_count] = p1; vert_count++;
                    n_ptr[vert_count] = n2; c_ptr[vert_count] = col3; v_ptr[vert_count] = p3; vert_count++;
                    n_ptr[vert_count] = n2; c_ptr[vert_count] = col2; v_ptr[vert_count] = p2; vert_count++;
                }
            }

            // Trim arrays al tamaño real
            vertices.resize(vert_count);
            normals.resize(vert_count);
            colors.resize(vert_count);

            Dictionary chunk_data;
            chunk_data["cx"] = cx;
            chunk_data["cz"] = cz;
            chunk_data["has_land"] = has_land;
            chunk_data["vertices"] = vertices;
            chunk_data["normals"] = normals;
            chunk_data["colors"] = colors;
            result.append(chunk_data);
        }
    }

    return result;
}

// ════════════════════════════════════════════════════════════
//  GENERATE MINIMAP DATA — loop de pixels en C++
// ════════════════════════════════════════════════════════════

PackedColorArray WorldGenCpp::generate_minimap_data(
    Object *world,
    float world_size_doubled,
    int resolution
) {
    int total = resolution * resolution;
    PackedColorArray pixel_data;
    pixel_data.resize(total);
    Color *data = pixel_data.ptrw();

    for (int px = 0; px < resolution; px++) {
        for (int pz = 0; pz < resolution; pz++) {
            float wx = ((float)px / (float)resolution) * world_size_doubled;
            float wz = ((float)pz / (float)resolution) * world_size_doubled;

            bool is_water = (bool)world->call("_is_water", wx, wz);
            Color color;

            if (is_water) {
                color = Color(0.15f, 0.40f, 0.65f); // Agua azul
            } else {
                color = (Color)world->call("_get_ground_color", wx, wz);
                // Oscurecer bosques
                float fv = (float)(double)world->call("_get_forest_noise_value", wx, wz);
                if (fv > 0.1f) {
                    float darken = (fv - 0.1f) * 0.4f;
                    if (darken > 0.15f) darken = 0.15f;
                    color.r *= (1.0f - darken);
                    color.g *= (1.0f - darken);
                    color.b *= (1.0f - darken);
                }
            }

            data[px * resolution + pz] = color;
        }
    }

    return pixel_data;
}

// ════════════════════════════════════════════════════════════
//  BIND METHODS
// ════════════════════════════════════════════════════════════

void WorldGenCpp::_bind_methods() {
    ClassDB::bind_method(D_METHOD("build_height_grid", "world", "world_size_doubled", "grid_res"),
        &WorldGenCpp::build_height_grid);
    ClassDB::bind_method(D_METHOD("build_water_grid", "world", "world_size_doubled", "grid_res"),
        &WorldGenCpp::build_water_grid);
    ClassDB::bind_method(D_METHOD("generate_terrain_chunks", "world", "world_size_doubled", "chunk_count", "chunk_res"),
        &WorldGenCpp::generate_terrain_chunks);
    ClassDB::bind_method(D_METHOD("generate_minimap_data", "world", "world_size_doubled", "resolution"),
        &WorldGenCpp::generate_minimap_data);
}
