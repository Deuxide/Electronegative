// Placeholder until a sprite is assigned: a circle coloured by state
if (sprite_index != noone) {
    draw_self();
} else {
    var _col = c_white;
    if (state == "wander") _col = c_yellow;
    if (state == "chase")  _col = c_red;
    draw_circle_colour(x, y, ENEMY_HALF + 1, _col, _col, false);
}

if (ENEMY_DEBUG_PATHS) {
    draw_set_colour(c_aqua);
    var _px = x;
    var _py = y;
    for (var _i = 0; _i < array_length(path); _i++) {
        var _nx = enemy_tile_center(path[_i].x);
        var _ny = enemy_tile_center(path[_i].y);
        draw_line(_px, _py, _nx, _ny);
        _px = _nx;
        _py = _ny;
    }
    draw_circle(x, y, path_profile.aggro_range, true);
    draw_set_colour(c_white);
}
