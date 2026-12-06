// Selection box: four corner brackets around the loot, shown while the
// player is within BSP_LOOT_SELECT_DIST px. Shared by Loot_0 and Loot_1.
draw_self()
if (instance_exists(Player_1) && distance_to_object(Player_1) <= BSP_LOOT_SELECT_DIST) {
    var _l = bbox_left - 1;
    var _t = bbox_top - 1;
    var _r = bbox_right + 2;     // bbox_right is the last pixel, so +2 leaves a 1 px gap
    var _b = bbox_bottom + 2;
    var _a = 4;                  // bracket arm length in px

    var _prev_col = draw_get_colour();
    draw_set_colour(c_white);

    // top-left
    draw_line(_l, _t, _l + _a, _t);
    draw_line(_l, _t, _l, _t + _a);
    // top-right
    draw_line(_r, _t, _r - _a, _t);
    draw_line(_r, _t, _r, _t + _a);
    // bottom-right
    draw_line(_r, _b, _r - _a, _b);
    draw_line(_r, _b, _r, _b - _a);
    // bottom-left
    draw_line(_l, _b, _l + _a, _b);
    draw_line(_l, _b, _l, _b - _a);

    draw_set_colour(_prev_col);
}
