#pragma once

struct AimbotSettings {
    bool enabled = false;
    bool silent = false;
    bool show_fov = false;
    bool silent_show_fov = false;
    bool prediction = true;
    bool vis_check = true;
    bool silent_vis_check = true;
    bool silent_perfect = false;
    bool grenade_warning = true;
    bool vehicle_aim = false;
    bool closest_priority = true;
    float fov_size = 120.0f;
    float max_distance = 300.0f;
    float silent_distance = 300.0f;
    float smooth = 2.5f;
    float silent_smooth = 1.0f;
    float silent_fov = 90.0f;
    int target_bone = 0;
    int trigger_mode = 1;
    int silent_bone = 0;
};

struct VisualSettings {
    bool boxes = true;
    bool health = true;
    bool skeleton = false;
    bool names = true;
    bool distance = true;
    bool snapline = true;
    bool indicators = false;
    bool indicator_fill = true;
    bool self_skeleton = false;
    bool draw_bots = true;
    bool jump_roll = false;
    float line_width = 1.5f;
    float indicator_size = 20.0f;
    float indicator_width = 50.0f;
    float indicator_distance = 180.0f;
    float box_color[4] = {1.0f, 1.0f, 1.0f, 1.0f};
    float skeleton_color[4] = {0.0f, 1.0f, 0.0f, 1.0f};
    float snapline_color[4] = {1.0f, 1.0f, 1.0f, 1.0f};
    float indicator_color[4] = {1.0f, 1.0f, 1.0f, 1.0f};
    float silent_color[4] = {1.0f, 0.0f, 0.0f, 1.0f};
};

struct ItemESPSettings {
    bool vehicles = false;
    bool metro_chests = true;
    bool snow = false;
    float max_distance = 200.0f;
};

struct LootESPSettings {
    bool enabled = false;
    bool weapons = false;
    bool attachments = false;
    bool scopes = false;
    bool ammo = false;
    bool health = false;
    bool backpacks = false;
    bool helmets = false;
    bool vests = false;
    bool lootbox = false;
    bool metro_items = true;
    bool rare_only = false;
    float max_distance = 150.0f;
};

inline AimbotSettings aim;
inline VisualSettings vis;
inline ItemESPSettings itemEsp;
inline LootESPSettings lootEsp;
