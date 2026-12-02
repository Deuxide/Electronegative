// ---- Sense: chase while the nearest player is in aggro range ----
var _p = instance_nearest(x, y, Player_Parent);
var _sees = (_p != noone) && (point_distance(x, y, _p.x, _p.y) <= path_profile.aggro_range);

if (_sees && state != "chase") {
    state = "chase";
    path = [];
    path_timer = 0;
}
if (!_sees && state == "chase") {
    state = "idle";
    path = [];
    wait_timer = irandom_range(path_profile.wait_min, path_profile.wait_max);
}

var _tx = enemy_tile_x(x);
var _ty = enemy_tile_y(y);

// ---- Think: decide the next path ----
if (state == "chase") {
    path_timer--;
    if (path_timer <= 0) {
        path_timer = path_profile.repath_frames;
        var _new = path_find(_tx, _ty, enemy_tile_x(_p.x), enemy_tile_y(_p.y), path_profile);
        if (_new != undefined) path = _new;
    }
} else {
    if (state == "wander" && array_length(path) == 0) {
        state = "idle";
        wait_timer = irandom_range(path_profile.wait_min, path_profile.wait_max);
    }
    if (state == "idle") {
        wait_timer--;
        if (wait_timer <= 0) {
            var _w = enemy_pick_wander(_tx, _ty, enemy_tile_x(home_x), enemy_tile_y(home_y), path_profile);
            if (_w != undefined) {
                path = _w;
                state = "wander";
            } else {
                wait_timer = path_profile.wait_min;
            }
        }
    }
}

// ---- Move along the path, one axis at a time so walls slide ----
if (array_length(path) > 0) {
    var _next = path[0];
    var _wx = enemy_tile_center(_next.x);
    var _wy = enemy_tile_center(_next.y);
    var _dist = point_distance(x, y, _wx, _wy);

    if (_dist <= spd) {
        // Waypoint reached (tile centres are always open)
        x = _wx;
        y = _wy;
        array_delete(path, 0, 1);
        stuck_timer = 0;
    } else {
        var _vx = (_wx - x) / _dist * spd;
        var _vy = (_wy - y) / _dist * spd;
        var _moved = false;
        if (enemy_box_open(x + _vx, y, sprite_index)) { x += _vx; _moved = true; }
        if (enemy_box_open(x, y + _vy, sprite_index)) { y += _vy; _moved = true; }

        if (_moved) stuck_timer = 0;
        else stuck_timer++;

        // Blocked for too long: drop the path and plan again
        if (stuck_timer > 20) {
            path = [];
            path_timer = 0;
            stuck_timer = 0;
        }
    }
}