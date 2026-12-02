#ifndef WORLD_GEN_CPP_H
#define WORLD_GEN_CPP_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/classes/object.hpp>

namespace godot {

class WorldGenCpp : public RefCounted {
    GDCLASS(WorldGenCpp, RefCounted);

public:
    WorldGenCpp();
    ~WorldGenCpp();

    // ── Build height grid ──
    // Llama world.get_height(x,z) para cada celda de la grilla
    // Retorna PackedFloat32Array con width*height floats
    PackedFloat32Array build_height_grid(
        Object *world,
        float world_size_doubled,
        float grid_res
    );

    // ── Build water grid ──
    // Llama world._is_water(x,z) para cada celda
    // Retorna PackedInt32Array con 0/1
    PackedInt32Array build_water_grid(
        Object *world,
        float world_size_doubled,
        float grid_res
    );

    // ── Generate terrain chunk mesh data ──
    // Para cada chunk, calcula vértices, normales y colores
    // llamando world.get_height() y world._get_ground_color()
    // Retorna Array de Dictionaries, uno por chunk:
    //   { "vertices": PackedVector3Array, "normals": PackedVector3Array,
    //     "colors": PackedColorArray, "has_land": bool,
    //     "cx": int, "cz": int }
    Array generate_terrain_chunks(
        Object *world,
        float world_size_doubled,
        int chunk_count,
        int chunk_res
    );

    // ── Generate minimap image data ──
    // Retorna PackedColorArray con res*res colores
    PackedColorArray generate_minimap_data(
        Object *world,
        float world_size_doubled,
        int resolution
    );

protected:
    static void _bind_methods();
};

} // namespace godot

#endif // WORLD_GEN_CPP_H
