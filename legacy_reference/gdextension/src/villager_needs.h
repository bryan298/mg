#ifndef VILLAGER_NEEDS_H
#define VILLAGER_NEEDS_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/vector3.hpp>

namespace godot {

class VillagerNeedsCpp : public RefCounted {
    GDCLASS(VillagerNeedsCpp, RefCounted);

public:
    // ── Stats base ──
    double health = 100.0;
    double energy = 100.0;
    double happiness = 75.0;
    double hunger = 100.0;
    double thirst = 100.0;
    double warmth = 100.0;
    bool is_alive = true;

    // ── Traits ──
    enum Trait {
        NORMAL = 0,
        EARLY_BIRD = 1,
        NIGHT_OWL = 2,
        GLUTTON = 3,
        SOCIABLE = 4,
        HARD_WORKER = 5,
    };
    Trait villager_trait = NORMAL;

    // ── Aging ──
    double age = 20.0;
    String age_category = "adult";
    int days_lived = 0;
    int days_without_food = 0;

    // ── Sickness ──
    bool is_sick = false;
    double sickness_timer = 0.0;
    String sickness_type = "";
    bool is_contagious = false;

    // ── Food variety ──
    Array recent_meals;
    double food_variety_bonus = 0.0;

    // ── Mood buffs ──
    Array mood_buffs;

    // ── Pregnancy ──
    bool is_pregnant = false;
    double pregnancy_timer = 0.0;
    bool gave_birth = false;

    // ── Death ──
    String cause_of_death = "";

    // ── Constants ──
    static constexpr double MAX_HEALTH = 100.0;
    static constexpr double MAX_ENERGY = 100.0;

    // ── States (must match Villager3D.State enum) ──
    // IMPORTANT: HOMELESS_RESTING=9 shifted all values >= 9 by +1
    // Working states
    static constexpr int STATE_GATHERING_PICKUP = 11;
    static constexpr int STATE_LUMBERJACK_CHOP = 15;
    static constexpr int STATE_CONSTRUCTING = 24;
    // Running states
    static constexpr int STATE_FLEEING_WOLF = 21;
    // Hauling states
    static constexpr int STATE_HAULING_TO_SITE = 23;
    // Sleeping
    static constexpr int STATE_SLEEPING = 3;
    // Eating
    static constexpr int STATE_EATING = 4;
    // Resting sit
    static constexpr int STATE_RESTING_SIT = 8;
    // Homeless resting (near campfire, no roof)
    static constexpr int STATE_HOMELESS_RESTING = 9;
    // Walking states
    static constexpr int STATE_WANDERING = 1;
    static constexpr int STATE_WALKING_HOME = 2;
    static constexpr int STATE_GATHERING_WALK = 10;
    static constexpr int STATE_GATHERING_RETURN = 12;
    static constexpr int STATE_LUMBERJACK_WALK = 14;
    static constexpr int STATE_LUMBERJACK_RETURN = 16;
    static constexpr int STATE_FETCHING_WATER = 17;
    static constexpr int STATE_CARRYING_WATER = 18;
    static constexpr int STATE_FETCHING_FOOD = 19;
    // Depositing
    static constexpr int STATE_DEPOSITING = 20;

    // ── Methods ──
    VillagerNeedsCpp();
    ~VillagerNeedsCpp();

    void tick(int state, double delta, bool is_night, int season,
             bool has_home, bool has_job, bool home_has_firewood,
             int home_quality, int population, bool is_raining);

    void feed(double amount);
    void drink(double amount);
    void register_meal(const String &food_type);
    void add_mood_buff(const String &buff_name, double amount, double duration);
    void add_mood_debuff(const String &buff_name, double amount, double duration);

    String age_one_day();
    void advance_pregnancy();
    bool try_pregnancy();
    double get_speed_multiplier() const;
    void try_contagion(Vector3 global_pos, Object *tracker);

    // ── Property getters/setters for Godot binding ──
    double get_health() const; void set_health(double val);
    double get_energy() const; void set_energy(double val);
    double get_happiness() const; void set_happiness(double val);
    double get_hunger() const; void set_hunger(double val);
    double get_thirst() const; void set_thirst(double val);
    double get_warmth() const; void set_warmth(double val);
    bool get_is_alive() const; void set_is_alive(bool val);
    bool get_is_sick() const; void set_is_sick(bool val);
    double get_sickness_timer() const; void set_sickness_timer(double val);
    String get_sickness_type() const; void set_sickness_type(const String &val);
    bool get_is_contagious() const; void set_is_contagious(bool val);
    double get_age() const; void set_age(double val);
    String get_age_category() const; void set_age_category(const String &val);
    int get_days_without_food() const; void set_days_without_food(int val);
    bool get_is_pregnant() const; void set_is_pregnant(bool val);
    double get_pregnancy_timer() const; void set_pregnancy_timer(double val);
    bool get_gave_birth() const; void set_gave_birth(bool val);
    String get_cause_of_death() const; void set_cause_of_death(const String &val);
    int get_villager_trait() const; void set_villager_trait(int val);
    Array get_mood_buffs() const; void set_mood_buffs(const Array &val);

protected:
    static void _bind_methods();

private:
    void _recalculate_variety();
    void _get_sick();
    bool _is_working_state(int state) const;
    bool _is_running_state(int state) const;
    bool _is_hauling_state(int state) const;
    bool _is_walking_state(int state) const;
};

} // namespace godot

VARIANT_ENUM_CAST(VillagerNeedsCpp::Trait);

#endif // VILLAGER_NEEDS_H
