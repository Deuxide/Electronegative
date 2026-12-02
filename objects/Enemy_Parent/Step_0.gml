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
    wait_timer = enemy_idle_frames(path_profile, personality);
}

// This enemy's own base speed
var _spd_now = spd * personality.speed_mult;

// ---- Think and move ----
if (state == "chase") {
    path_timer--;
    if (path_timer <= 0) {
        path_timer = path_profile.repath_frames;

        // Aim a little off the player so enemies don't all converge on one line.
        // Falls back to the exact player position if the offset point is blocked.
        var _off = enemy_aim_offset(personality);
        var _tx = clamp(_p.x + _off.x, 0, room_width - 1);
        var _ty = clamp(_p.y + _off.y, 0, room_height - 1);
        if (!enemy_path_to(path, x, y, _tx, _ty, _spd_now, path_profile.allow_diagonal)) {
            enemy_path_to(path, x, y, _p.x, _p.y, _spd_now, path_profile.allow_diagonal);
        }
    }
} else {
    // path_speed drops to 0 when a wander path reaches its end
    if (state == "wander" && path_speed == 0) {
        state = "idle";
        wait_timer = enemy_idle_frames(path_profile, personality);
    }
    if (state == "idle") {
        wait_timer--;
        if (wait_timer <= 0) {
            var _ok = enemy_pick_wander(path, x, y, enemy_tile_x(home_x), enemy_tile_y(home_y), _spd_now, path_profile);
            if (_ok) {
                state = "wander";
            } else {
                wait_timer = path_profile.wait_min;
            }
        }
    }
}

// ---- Wobble: speed rises and falls while a path is running ----
// Only while moving (path_speed > 0), so the end-of-path stop still works.
if (path_speed > 0) {
    var _wave = sin(current_time * personality.wobble_rate + personality.wobble_phase);
    path_speed = max(0.2, _spd_now * (1 + personality.wobble_amp * _wave));
}
