#include "villager_needs.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <cmath>
#include <algorithm>

using namespace godot;

// ── Helper: clamp ──
static inline double clampd(double val, double lo, double hi) {
    return std::max(lo, std::min(val, hi));
}

// ── Helper: inverse_lerp ──
static inline double inverse_lerp(double from, double to, double value) {
    if (std::abs(to - from) < 1e-12) return 0.0;
    return (value - from) / (to - from);
}

// ── Helper: move_toward ──
static inline double move_toward(double from, double to, double max_delta) {
    if (std::abs(to - from) <= max_delta) return to;
    return from + (to > from ? max_delta : -max_delta);
}

// ═══════════════════════════════════════════════════════════
//  State category checks
// ═══════════════════════════════════════════════════════════

bool VillagerNeedsCpp::_is_working_state(int state) const {
    return state == STATE_GATHERING_PICKUP || state == STATE_LUMBERJACK_CHOP || state == STATE_CONSTRUCTING;
}

bool VillagerNeedsCpp::_is_running_state(int state) const {
    return state == STATE_FLEEING_WOLF;
}

bool VillagerNeedsCpp::_is_hauling_state(int state) const {
    return state == STATE_HAULING_TO_SITE;
}

bool VillagerNeedsCpp::_is_walking_state(int state) const {
    return state == STATE_WANDERING || state == STATE_WALKING_HOME ||
           state == STATE_GATHERING_WALK || state == STATE_GATHERING_RETURN ||
           state == STATE_LUMBERJACK_WALK || state == STATE_LUMBERJACK_RETURN ||
           state == STATE_FETCHING_WATER || state == STATE_CARRYING_WATER ||
           state == STATE_FETCHING_FOOD;
}

// ═══════════════════════════════════════════════════════════
//  Constructor / Destructor
// ═══════════════════════════════════════════════════════════

VillagerNeedsCpp::VillagerNeedsCpp() {}
VillagerNeedsCpp::~VillagerNeedsCpp() {}

// ═══════════════════════════════════════════════════════════
//  tick() — THE HOT PATH (500 calls per frame)
// ═══════════════════════════════════════════════════════════

void VillagerNeedsCpp::tick(int state, double delta, bool is_night, int season,
                            bool has_home, bool has_job, bool home_has_firewood,
                            int home_quality, int population, bool is_raining) {
    if (!is_alive) return;

    // ── Age multiplier (1.0 normal, up to 1.3 at 65) ──
    double age_mult = 1.0 + clampd(inverse_lerp(45.0, 65.0, age), 0.0, 1.0) * 0.3;

    // ════ ENERGY ═════════════════════════════════════════
    if (_is_working_state(state)) {
        double decay = 1.0;
        if (villager_trait == HARD_WORKER) decay *= 0.75;
        decay *= age_mult;
        energy = std::max(energy - delta * decay, 0.0);
    } else if (_is_running_state(state)) {
        double run_cost = 1.5 * age_mult;
        energy = std::max(energy - delta * run_cost, 0.0);
    } else if (_is_hauling_state(state)) {
        double haul_cost = 0.8 * age_mult;
        energy = std::max(energy - delta * haul_cost, 0.0);
    } else if (_is_walking_state(state)) {
        double walk_cost = 0.5 * age_mult;
        energy = std::max(energy - delta * walk_cost, 0.0);
    } else if (state == STATE_SLEEPING) {
        double regen = 8.0;
        if (is_sick) regen *= 1.5;
        if (!has_home) regen *= 0.4;
        else if (home_quality <= 1) regen *= 0.7;
        else if (home_quality >= 3) regen *= 1.2;
        if (hunger < 30.0) regen *= 0.7;
        if (warmth < 40.0) regen *= 0.8;
        energy = std::min(energy + delta * regen, MAX_ENERGY);
    } else if (state == STATE_RESTING_SIT) {
        energy = std::min(energy + delta * 5.0, MAX_ENERGY);
    } else if (state == STATE_EATING) {
        energy = std::min(energy + delta * 3.0, MAX_ENERGY);
    }
    // else: IDLE, SOCIALIZING, etc. — no energy change

    // ════ HUNGER ═════════════════════════════════════════
    double h_decay = 0.13;
    if (_is_working_state(state)) h_decay = 0.18;
    else if (_is_walking_state(state) || state == 7) h_decay = 0.12; // Exhausted=7
    else if (state == STATE_SLEEPING) h_decay = 0.03;
    if (villager_trait == GLUTTON) h_decay *= 1.3;
    if (is_sick) h_decay *= 1.2;
    if (season == 3) h_decay *= 1.15; // Winter
    hunger = std::max(hunger - delta * h_decay, 0.0);

    // ════ WARMTH (season + night + rain + shelter aware) ═════
    // Base decay rate per season (per second, outdoors, daytime)
    //   Spring: mild, slight chill at night
    //   Summer: warm, almost no decay
    //   Autumn: cool, noticeable at night
    //   Winter: cold always, brutal at night
    double warmth_decay = 0.0;
    double warmth_regen = 0.0;
    bool is_indoors = (state == STATE_SLEEPING && has_home) ||
                      (state == STATE_EATING && has_home) ||
                      (state == STATE_RESTING_SIT && has_home);

    if (season == 0) { // SPRING
        if (is_night) warmth_decay = 0.3;
        else warmth_regen = 1.2;
    } else if (season == 1) { // SUMMER
        if (is_night) warmth_decay = 0.1;
        else warmth_regen = 2.0; // Warm sun
    } else if (season == 2) { // AUTUMN
        if (is_night) warmth_decay = 0.8;
        else warmth_decay = 0.15; // Cool days
    } else { // WINTER
        if (is_night) warmth_decay = 2.0;
        else warmth_decay = 0.8;
    }

    // Rain penalty: getting wet makes you cold (much worse without shelter)
    if (is_raining && !is_indoors) {
        warmth_decay += 1.0;          // Doubled rain penalty (was 0.5)
        warmth_regen = 0.0;           // Can't warm up in rain
        // Homeless resting outside in rain — soaked, miserable
        if (state == STATE_HOMELESS_RESTING) {
            warmth_decay += 0.3;      // Extra penalty: no roof at all
        }
    }

    // Shelter reduces decay massively
    if (is_indoors) {
        warmth_decay *= 0.15; // Walls block 85% of cold
        warmth_regen += 1.5;  // Base indoor warmth
        // Firewood bonus: fireplace keeps you toasty
        if (home_has_firewood) {
            warmth_regen += 3.0;
        }
        // Better house = better insulation
        if (home_quality >= 3) warmth_regen += 1.0;      // Stone house
        else if (home_quality >= 2) warmth_regen += 0.5;  // Wooden house
    }

    // Working generates body heat (slight warmth recovery)
    if (_is_working_state(state) || _is_hauling_state(state)) {
        warmth_regen += 0.3;
    }
    // Running generates heat too
    if (_is_running_state(state)) {
        warmth_regen += 0.5;
    }

    // Apply warmth change
    double warmth_change = warmth_regen - warmth_decay;
    warmth = clampd(warmth + warmth_change * delta, 0.0, 100.0);

    // ════ THIRST ═════════════════════════════════════════
    double t_decay = 0.18;
    if (state == STATE_SLEEPING) t_decay *= 0.2;
    if (villager_trait == GLUTTON) t_decay *= 1.3;
    if (is_sick && sickness_type == "food_poisoning") t_decay *= 1.5;
    thirst = std::max(thirst - delta * t_decay, 0.0);



    // ════ MOOD BUFFS DECAY ══════════════════════════════
    for (int i = mood_buffs.size() - 1; i >= 0; i--) {
        Dictionary buff = mood_buffs[i];
        double timer = (double)buff["timer"] - delta;
        if (timer <= 0.0) {
            mood_buffs.remove_at(i);
        } else {
            buff["timer"] = timer;
            mood_buffs[i] = buff;
        }
    }

    // ════ SICKNESS ══════════════════════════════════════
    if (is_sick) {
        sickness_timer -= delta / 20.0;
        if (sickness_timer <= 0.0) {
            is_sick = false;
            sickness_type = "";
        }
    }

    // ════ STARVATION — health loss when hunger = 0 ═════
    if (hunger <= 0.0) {
        health = std::max(health - delta * 0.55, 0.0);  // ~10-14h game time to die
        if (health <= 0.0) {
            is_alive = false;
            cause_of_death = "inanición";
        }
    }

    // ════ DEHYDRATION — health loss when thirst = 0 ════
    if (thirst <= 0.0) {
        health = std::max(health - delta * 0.70, 0.0);  // Faster than hunger
        if (health <= 0.0) {
            is_alive = false;
            cause_of_death = "deshidratación";
        }
    }

    // ════ HAPPINESS (MULTIMODAL) ════════════════════════
    double target = 55.0;

    // Hunger
    if (hunger > 70.0) target += 5.0;
    else if (hunger > 40.0) target += 2.0;
    else if (hunger <= 0.0) target -= 30.0;
    else if (hunger < 20.0) target -= 20.0;
    else if (hunger < 40.0) target -= 8.0;

    // Days without food
    if (days_without_food >= 1) target -= 15.0 * days_without_food;

    // Thirst
    if (thirst > 70.0) target += 5.0;
    else if (thirst > 40.0) target += 2.0;
    else if (thirst <= 0.0) target -= 30.0;
    else if (thirst < 20.0) target -= 20.0;
    else if (thirst < 40.0) target -= 8.0;

    // Food variety
    target += food_variety_bonus;

    // Housing
    if (has_home) {
        if (home_quality >= 3) target += 10.0;
        else if (home_quality >= 2) target += 7.0;
        else target += 3.0;
    } else {
        target -= 3.0;
    }

    // Job
    if (has_job) target += 3.0;

    // Warmth
    if (warmth > 60.0) target += 3.0;
    else if (warmth < 30.0) target -= 10.0;

    // Health / Sickness
    if (is_sick) target -= 10.0;
    if (age > 60.0) target -= 3.0;
    if (energy < 20.0) target -= 3.0;

    // Population
    if (population <= 1) target -= 5.0;
    else if (population <= 3) target -= 2.0;
    else if (population >= 9) target += 5.0;
    else if (population >= 6) target += 3.0;

    // Temporary buffs
    for (int i = 0; i < mood_buffs.size(); i++) {
        Dictionary buff = mood_buffs[i];
        target += (double)buff["amount"];
    }

    if (is_pregnant) target += 5.0;
    if (season != 3 && !is_night) target += 2.0;
    if (energy > 80.0) target += 3.0;

    target = clampd(target, 0.0, 100.0);
    happiness = move_toward(happiness, target, delta * 0.3);

    // ════ HEALTH ════════════════════════════════════════
    double health_delta = 0.0;

    if (warmth <= 0.0) health_delta -= 1.5;
    else if (warmth < 20.0) health_delta -= 0.5;

    if (is_sick) {
        if (sickness_type == "plague") health_delta -= 1.0;
        else if (sickness_type == "cold") health_delta -= 0.3;
        else if (sickness_type == "food_poisoning") health_delta -= 0.5;
    }

    if (health_delta >= 0.0 && hunger > 50.0 && thirst > 50.0 && warmth > 40.0 && !is_sick) {
        health_delta = 0.2;
    }

    health = clampd(health + health_delta * delta, 0.0, MAX_HEALTH);

    if (health <= 0.0) {
        is_alive = false;
        if (hunger <= 0.0) cause_of_death = "hambre";
        else if (thirst <= 0.0) cause_of_death = "sed";
        else if (warmth <= 0.0) cause_of_death = "hipotermia";
        else if (is_sick) cause_of_death = sickness_type;
        else cause_of_death = "desconocida";
    }
}

// ═══════════════════════════════════════════════════════════
//  Feeding
// ═══════════════════════════════════════════════════════════

void VillagerNeedsCpp::feed(double amount) {
    hunger = std::min(hunger + amount, 100.0);
}

void VillagerNeedsCpp::drink(double amount) {
    thirst = std::min(thirst + amount, 100.0);
}

void VillagerNeedsCpp::register_meal(const String &food_type) {
    recent_meals.push_back(food_type);
    if (recent_meals.size() > 6) {
        recent_meals.pop_front();
    }
    _recalculate_variety();

    // Food preference trait
    static const char* prefs[] = {"meat", "fruit", "bread", "meat", "bread", "vegetable"};
    String preferred = prefs[(int)villager_trait];
    if (food_type == preferred) {
        add_mood_buff("favorite_food", 8.0, 60.0);
    }
    if (food_variety_bonus >= 10.0) {
        add_mood_buff("good_variety", 5.0, 40.0);
    }
}

void VillagerNeedsCpp::_recalculate_variety() {
    Dictionary unique;
    for (int i = 0; i < recent_meals.size(); i++) {
        unique[recent_meals[i]] = true;
    }
    food_variety_bonus = std::max(0.0, ((double)unique.size() - 1.0) * 5.0);
}

// ═══════════════════════════════════════════════════════════
//  Mood Buffs
// ═══════════════════════════════════════════════════════════

void VillagerNeedsCpp::add_mood_buff(const String &buff_name, double amount, double duration) {
    for (int i = 0; i < mood_buffs.size(); i++) {
        Dictionary buff = mood_buffs[i];
        if ((String)buff["name"] == buff_name) {
            buff["timer"] = duration;
            mood_buffs[i] = buff;
            return;
        }
    }
    Dictionary new_buff;
    new_buff["name"] = buff_name;
    new_buff["amount"] = amount;
    new_buff["timer"] = duration;
    mood_buffs.push_back(new_buff);
}

void VillagerNeedsCpp::add_mood_debuff(const String &buff_name, double amount, double duration) {
    add_mood_buff(buff_name, -amount, duration);
}

// ═══════════════════════════════════════════════════════════
//  Aging
// ═══════════════════════════════════════════════════════════

String VillagerNeedsCpp::age_one_day() {
    days_lived += 1;
    age += 1.0 / 30.0;

    if (hunger < 10.0) {
        days_without_food += 1;
        if (days_without_food >= 3) {
            is_alive = false;
            cause_of_death = "inanición";
            return "inanición";
        }
    } else {
        days_without_food = 0;
    }

    if (age < 14.0) age_category = "child";
    else if (age < 55.0) age_category = "adult";
    else age_category = "elder";

    advance_pregnancy();

    if (age > 65.0) {
        double death_chance = (age - 65.0) * 0.003;
        if (UtilityFunctions::randf() < death_chance) {
            is_alive = false;
            cause_of_death = "vejez";
            return "vejez";
        }
    }

    if (!is_sick) {
        double sick_chance = 0.002;
        if (age > 55.0) sick_chance += 0.003;
        if (hunger < 30.0) sick_chance += 0.005;
        if (warmth < 30.0) sick_chance += 0.008;
        if (UtilityFunctions::randf() < sick_chance) {
            _get_sick();
            return sickness_type;
        }
    }

    return "";
}

void VillagerNeedsCpp::advance_pregnancy() {
    if (!is_pregnant) return;
    pregnancy_timer -= 1.0;
    if (pregnancy_timer <= 0.0) {
        is_pregnant = false;
        gave_birth = true;
    }
}

void VillagerNeedsCpp::_get_sick() {
    is_sick = true;
    if (warmth < 30.0) {
        sickness_type = "cold";
        sickness_timer = UtilityFunctions::randf_range(2.0, 4.0);
        is_contagious = true;
    } else if (hunger < 20.0) {
        sickness_type = "food_poisoning";
        sickness_timer = UtilityFunctions::randf_range(1.0, 2.0);
        is_contagious = false;
    } else {
        sickness_type = "cold";
        sickness_timer = UtilityFunctions::randf_range(2.0, 5.0);
        is_contagious = true;
    }
}

bool VillagerNeedsCpp::try_pregnancy() {
    if (is_pregnant || age < 16.0 || age > 45.0) return false;
    if (age_category != "adult") return false;
    if (health < 50.0 || hunger < 40.0) return false;
    if (happiness < 40.0) return false;
    double chance = 0.008;
    if (happiness > 70.0) chance *= 1.5;
    if (UtilityFunctions::randf() < chance) {
        is_pregnant = true;
        pregnancy_timer = 30.0;
        return true;
    }
    return false;
}

// ═══════════════════════════════════════════════════════════
//  Speed multiplier
// ═══════════════════════════════════════════════════════════

double VillagerNeedsCpp::get_speed_multiplier() const {
    double m = 1.0;
    if (energy < 15.0) m *= 0.6;
    if (health < 30.0) m *= 0.7;
    if (is_sick) m *= 0.75;
    if (warmth < 20.0) m *= 0.7;

    // Age penalty: 45→65 loses 20% speed
    double age_penalty = clampd(inverse_lerp(45.0, 65.0, age), 0.0, 1.0) * 0.2;
    m *= (1.0 - age_penalty);

    if (age < 14.0) m *= 0.8;
    return m;
}

// ═══════════════════════════════════════════════════════════
//  Godot Bindings
// ═══════════════════════════════════════════════════════════

void VillagerNeedsCpp::_bind_methods() {
    // ── Properties ──
    ClassDB::bind_method(D_METHOD("get_health"), &VillagerNeedsCpp::get_health);
    ClassDB::bind_method(D_METHOD("set_health", "val"), &VillagerNeedsCpp::set_health);
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "health"), "set_health", "get_health");

    ClassDB::bind_method(D_METHOD("get_energy"), &VillagerNeedsCpp::get_energy);
    ClassDB::bind_method(D_METHOD("set_energy", "val"), &VillagerNeedsCpp::set_energy);
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "energy"), "set_energy", "get_energy");

    ClassDB::bind_method(D_METHOD("get_happiness"), &VillagerNeedsCpp::get_happiness);
    ClassDB::bind_method(D_METHOD("set_happiness", "val"), &VillagerNeedsCpp::set_happiness);
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "happiness"), "set_happiness", "get_happiness");

    ClassDB::bind_method(D_METHOD("get_hunger"), &VillagerNeedsCpp::get_hunger);
    ClassDB::bind_method(D_METHOD("set_hunger", "val"), &VillagerNeedsCpp::set_hunger);
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "hunger"), "set_hunger", "get_hunger");

    ClassDB::bind_method(D_METHOD("get_thirst"), &VillagerNeedsCpp::get_thirst);
    ClassDB::bind_method(D_METHOD("set_thirst", "val"), &VillagerNeedsCpp::set_thirst);
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "thirst"), "set_thirst", "get_thirst");

    ClassDB::bind_method(D_METHOD("get_warmth"), &VillagerNeedsCpp::get_warmth);
    ClassDB::bind_method(D_METHOD("set_warmth", "val"), &VillagerNeedsCpp::set_warmth);
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "warmth"), "set_warmth", "get_warmth");

    ClassDB::bind_method(D_METHOD("get_is_alive"), &VillagerNeedsCpp::get_is_alive);
    ClassDB::bind_method(D_METHOD("set_is_alive", "val"), &VillagerNeedsCpp::set_is_alive);
    ADD_PROPERTY(PropertyInfo(Variant::BOOL, "is_alive"), "set_is_alive", "get_is_alive");

    ClassDB::bind_method(D_METHOD("get_is_sick"), &VillagerNeedsCpp::get_is_sick);
    ClassDB::bind_method(D_METHOD("set_is_sick", "val"), &VillagerNeedsCpp::set_is_sick);
    ADD_PROPERTY(PropertyInfo(Variant::BOOL, "is_sick"), "set_is_sick", "get_is_sick");

    ClassDB::bind_method(D_METHOD("get_sickness_timer"), &VillagerNeedsCpp::get_sickness_timer);
    ClassDB::bind_method(D_METHOD("set_sickness_timer", "val"), &VillagerNeedsCpp::set_sickness_timer);
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "sickness_timer"), "set_sickness_timer", "get_sickness_timer");

    ClassDB::bind_method(D_METHOD("get_sickness_type"), &VillagerNeedsCpp::get_sickness_type);
    ClassDB::bind_method(D_METHOD("set_sickness_type", "val"), &VillagerNeedsCpp::set_sickness_type);
    ADD_PROPERTY(PropertyInfo(Variant::STRING, "sickness_type"), "set_sickness_type", "get_sickness_type");

    ClassDB::bind_method(D_METHOD("get_is_contagious"), &VillagerNeedsCpp::get_is_contagious);
    ClassDB::bind_method(D_METHOD("set_is_contagious", "val"), &VillagerNeedsCpp::set_is_contagious);
    ADD_PROPERTY(PropertyInfo(Variant::BOOL, "is_contagious"), "set_is_contagious", "get_is_contagious");

    ClassDB::bind_method(D_METHOD("get_age"), &VillagerNeedsCpp::get_age);
    ClassDB::bind_method(D_METHOD("set_age", "val"), &VillagerNeedsCpp::set_age);
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "age"), "set_age", "get_age");

    ClassDB::bind_method(D_METHOD("get_age_category"), &VillagerNeedsCpp::get_age_category);
    ClassDB::bind_method(D_METHOD("set_age_category", "val"), &VillagerNeedsCpp::set_age_category);
    ADD_PROPERTY(PropertyInfo(Variant::STRING, "age_category"), "set_age_category", "get_age_category");

    ClassDB::bind_method(D_METHOD("get_days_without_food"), &VillagerNeedsCpp::get_days_without_food);
    ClassDB::bind_method(D_METHOD("set_days_without_food", "val"), &VillagerNeedsCpp::set_days_without_food);
    ADD_PROPERTY(PropertyInfo(Variant::INT, "days_without_food"), "set_days_without_food", "get_days_without_food");

    ClassDB::bind_method(D_METHOD("get_is_pregnant"), &VillagerNeedsCpp::get_is_pregnant);
    ClassDB::bind_method(D_METHOD("set_is_pregnant", "val"), &VillagerNeedsCpp::set_is_pregnant);
    ADD_PROPERTY(PropertyInfo(Variant::BOOL, "is_pregnant"), "set_is_pregnant", "get_is_pregnant");

    ClassDB::bind_method(D_METHOD("get_pregnancy_timer"), &VillagerNeedsCpp::get_pregnancy_timer);
    ClassDB::bind_method(D_METHOD("set_pregnancy_timer", "val"), &VillagerNeedsCpp::set_pregnancy_timer);
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "pregnancy_timer"), "set_pregnancy_timer", "get_pregnancy_timer");

    ClassDB::bind_method(D_METHOD("get_gave_birth"), &VillagerNeedsCpp::get_gave_birth);
    ClassDB::bind_method(D_METHOD("set_gave_birth", "val"), &VillagerNeedsCpp::set_gave_birth);
    ADD_PROPERTY(PropertyInfo(Variant::BOOL, "gave_birth"), "set_gave_birth", "get_gave_birth");

    ClassDB::bind_method(D_METHOD("get_cause_of_death"), &VillagerNeedsCpp::get_cause_of_death);
    ClassDB::bind_method(D_METHOD("set_cause_of_death", "val"), &VillagerNeedsCpp::set_cause_of_death);
    ADD_PROPERTY(PropertyInfo(Variant::STRING, "cause_of_death"), "set_cause_of_death", "get_cause_of_death");

    ClassDB::bind_method(D_METHOD("get_villager_trait"), &VillagerNeedsCpp::get_villager_trait);
    ClassDB::bind_method(D_METHOD("set_villager_trait", "val"), &VillagerNeedsCpp::set_villager_trait);
    ADD_PROPERTY(PropertyInfo(Variant::INT, "villager_trait"), "set_villager_trait", "get_villager_trait");

    ClassDB::bind_method(D_METHOD("get_mood_buffs"), &VillagerNeedsCpp::get_mood_buffs);
    ClassDB::bind_method(D_METHOD("set_mood_buffs", "val"), &VillagerNeedsCpp::set_mood_buffs);
    ADD_PROPERTY(PropertyInfo(Variant::ARRAY, "mood_buffs"), "set_mood_buffs", "get_mood_buffs");

    // ── Methods ──
    ClassDB::bind_method(D_METHOD("tick", "state", "delta", "is_night", "season",
                                  "has_home", "has_job", "home_has_firewood",
                                  "home_quality", "population", "is_raining"),
                         &VillagerNeedsCpp::tick);
    ClassDB::bind_method(D_METHOD("feed", "amount"), &VillagerNeedsCpp::feed);
    ClassDB::bind_method(D_METHOD("drink", "amount"), &VillagerNeedsCpp::drink);
    ClassDB::bind_method(D_METHOD("register_meal", "food_type"), &VillagerNeedsCpp::register_meal);
    ClassDB::bind_method(D_METHOD("add_mood_buff", "buff_name", "amount", "duration"), &VillagerNeedsCpp::add_mood_buff);
    ClassDB::bind_method(D_METHOD("add_mood_debuff", "buff_name", "amount", "duration"), &VillagerNeedsCpp::add_mood_debuff);
    ClassDB::bind_method(D_METHOD("age_one_day"), &VillagerNeedsCpp::age_one_day);
    ClassDB::bind_method(D_METHOD("advance_pregnancy"), &VillagerNeedsCpp::advance_pregnancy);
    ClassDB::bind_method(D_METHOD("try_pregnancy"), &VillagerNeedsCpp::try_pregnancy);
    ClassDB::bind_method(D_METHOD("get_speed_multiplier"), &VillagerNeedsCpp::get_speed_multiplier);
    ClassDB::bind_method(D_METHOD("try_contagion", "global_pos", "tracker"), &VillagerNeedsCpp::try_contagion);
}

// ═══════════════════════════════════════════════════════════
//  Contagion (uses tracker)
// ═══════════════════════════════════════════════════════════
void VillagerNeedsCpp::try_contagion(Vector3 global_pos, Object *tracker) {
    if (!is_sick || !is_contagious || !tracker) return;

    Array nearby = tracker->call("get_nearby", global_pos, 5.0, "villagers");
    for (int i = 0; i < nearby.size(); i++) {
        Object *v = Object::cast_to<Object>(nearby[i]);
        if (!v) continue;

        Object *needs = Object::cast_to<Object>(v->get("needs"));
        if (!needs) continue;
        if ((bool)needs->get("is_sick") || (double)needs->get("age") < 5.0) continue;

        double chance = 0.05;
        if ((double)needs->get("age") > 55.0) chance += 0.05;
        if ((double)needs->get("hunger") < 40.0) chance += 0.03;

        if (UtilityFunctions::randf() < chance) {
            needs->set("sickness_type", "cold");
            needs->set("sickness_timer", UtilityFunctions::randf_range(2.0, 4.0));
            needs->set("is_sick", true);
            needs->set("is_contagious", true);
            break; // Only one per tick
        }
    }
}

// ═══════════════════════════════════════════════════════════
//  Property getters/setters (inline in header would be better
//  but keeping it simple for GDExtension)
// ═══════════════════════════════════════════════════════════

// We need these simple getters/setters for property binding
double VillagerNeedsCpp::get_health() const { return health; }
void VillagerNeedsCpp::set_health(double val) { health = val; }
double VillagerNeedsCpp::get_energy() const { return energy; }
void VillagerNeedsCpp::set_energy(double val) { energy = val; }
double VillagerNeedsCpp::get_happiness() const { return happiness; }
void VillagerNeedsCpp::set_happiness(double val) { happiness = val; }
double VillagerNeedsCpp::get_hunger() const { return hunger; }
void VillagerNeedsCpp::set_hunger(double val) { hunger = val; }
double VillagerNeedsCpp::get_thirst() const { return thirst; }
void VillagerNeedsCpp::set_thirst(double val) { thirst = val; }
double VillagerNeedsCpp::get_warmth() const { return warmth; }
void VillagerNeedsCpp::set_warmth(double val) { warmth = val; }
bool VillagerNeedsCpp::get_is_alive() const { return is_alive; }
void VillagerNeedsCpp::set_is_alive(bool val) { is_alive = val; }
bool VillagerNeedsCpp::get_is_sick() const { return is_sick; }
void VillagerNeedsCpp::set_is_sick(bool val) { is_sick = val; }
double VillagerNeedsCpp::get_sickness_timer() const { return sickness_timer; }
void VillagerNeedsCpp::set_sickness_timer(double val) { sickness_timer = val; }
String VillagerNeedsCpp::get_sickness_type() const { return sickness_type; }
void VillagerNeedsCpp::set_sickness_type(const String &val) { sickness_type = val; }
bool VillagerNeedsCpp::get_is_contagious() const { return is_contagious; }
void VillagerNeedsCpp::set_is_contagious(bool val) { is_contagious = val; }
double VillagerNeedsCpp::get_age() const { return age; }
void VillagerNeedsCpp::set_age(double val) { age = val; }
String VillagerNeedsCpp::get_age_category() const { return age_category; }
void VillagerNeedsCpp::set_age_category(const String &val) { age_category = val; }
int VillagerNeedsCpp::get_days_without_food() const { return days_without_food; }
void VillagerNeedsCpp::set_days_without_food(int val) { days_without_food = val; }
bool VillagerNeedsCpp::get_is_pregnant() const { return is_pregnant; }
void VillagerNeedsCpp::set_is_pregnant(bool val) { is_pregnant = val; }
double VillagerNeedsCpp::get_pregnancy_timer() const { return pregnancy_timer; }
void VillagerNeedsCpp::set_pregnancy_timer(double val) { pregnancy_timer = val; }
bool VillagerNeedsCpp::get_gave_birth() const { return gave_birth; }
void VillagerNeedsCpp::set_gave_birth(bool val) { gave_birth = val; }
String VillagerNeedsCpp::get_cause_of_death() const { return cause_of_death; }
void VillagerNeedsCpp::set_cause_of_death(const String &val) { cause_of_death = val; }
int VillagerNeedsCpp::get_villager_trait() const { return (int)villager_trait; }
void VillagerNeedsCpp::set_villager_trait(int val) { villager_trait = (Trait)val; }
Array VillagerNeedsCpp::get_mood_buffs() const { return mood_buffs; }
void VillagerNeedsCpp::set_mood_buffs(const Array &val) { mood_buffs = val; }
