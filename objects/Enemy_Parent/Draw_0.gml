// Placeholder until a sprite is assigned: a circle coloured by state
if (sprite_index != noone) {
    draw_self();
} else {
    var _col = c_white;
    if (state == "wander") _col = c_yellow;
    if (state == "chase")  _col = c_red;
    draw_circle_colour(x, y, ENEMY_HALF + 10, _col, _col, false);
}

if (ENEMY_DEBUG_PATHS) {
    draw_set_colour(c_aqua);
    draw_path(path, x, y, true);
    draw_set_colour(c_white);
    draw_circle(x, y, path_profile.aggro_range, true);
}
