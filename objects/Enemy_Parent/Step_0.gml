// ---- Sense: chase while the nearest player is in aggro range ----
var _p = instance_nearest(x, y, Player_Parent);
var _sees = (_p != noone) && (point_distance(x, y, _p.x, _p.y) <= path_profile.aggro_range);

if (_sees && state != "chase") {
    state = "chase";
    path_end();
    path_timer = 0;
}
if (!_sees && state == "chase") {
    state = "idle";
    path_end();
    wait_timer = irandom_range(path_profile.wait_min, path_profile.wait_max);
}

// ---- Think and move ----
if (state == "chase") {
    // Replan every few frames; the path resource moves the enemy along it
    path_timer--;
    if (path_timer <= 0) {
        path_timer = path_profile.repath_frames;
        enemy_path_to(path, x, y, _p.x, _p.y, spd, path_profile.allow_diagonal);
    }
} else {
    // path_speed drops to 0 when a wander path reaches its end
    if (state == "wander" && path_speed == 0) {
        state = "idle";
        wait_timer = irandom_range(path_profile.wait_min, path_profile.wait_max);
    }
    if (state == "idle") {
        wait_timer--;
        if (wait_timer <= 0) {
            var _ok = enemy_pick_wander(path, x, y, enemy_tile_x(home_x), enemy_tile_y(home_y), spd, path_profile);
            if (_ok) {
                state = "wander";
            } else {
                wait_timer = path_profile.wait_min;
            }
        }
    }
}
