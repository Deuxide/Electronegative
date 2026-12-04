// ---- Burn glow: orange pulse behind the enemy while it's burning ----
if (status_has(id, "burn")) {
    var _pulse = 0.35 + 0.15 * sin(current_time / 120);
    gpu_set_blendmode(bm_add);
    if (sprite_index != noone) {
        draw_sprite_ext(sprite_index, image_index, x, y, image_xscale * 1.25, image_yscale * 1.25, image_angle, c_orange, _pulse);
    } else {
        draw_set_alpha(_pulse);
        draw_circle_colour(x, y, ENEMY_HALF + 14, c_orange, c_orange, false);
        draw_set_alpha(1);
    }
    gpu_set_blendmode(bm_normal);
}

// ---- Hit flash: white for a few frames after hp drops ----
var _flashing = flash_timer > 0;
if (_flashing) flash_timer--;

if (sprite_index != noone) {
    draw_self();
    if (_flashing) {
        // Additive pass brightens the sprite toward white, no shader needed
        gpu_set_blendmode(bm_add);
        draw_sprite_ext(sprite_index, image_index, x, y, image_xscale, image_yscale, image_angle, c_white, 1);
        gpu_set_blendmode(bm_normal);
    }
} else {
    // Idle is silver so the white flash stands out
    var _col = c_silver;
    if (state == "wander") _col = c_yellow;
    if (state == "chase")  _col = c_red;
    if (state == "burn")   _col = status_has(id, "burn") ? c_orange : c_aqua;   // aqua = dazzled
    if (_flashing) _col = c_white;
    draw_circle_colour(x, y, ENEMY_HALF + 10, _col, _col, false);
}

// ---- Damage numbers: float up from the top right and fade out ----
// ---- Damage numbers: Font1 digits, float up from the top right and fade out ----
for (var i = 0; i < array_length(dmg_pops); i++) {
    var _pop = dmg_pops[i];
    var _t = _pop.age / DMG_POP_LIFE;
    draw_set_alpha(1 - _t);
    draw_sprite_number(Font1, _pop.val * 5, x + DMG_POP_OFF_X, y - DMG_POP_OFF_Y - _t * DMG_POP_RISE, 0.5, 1);
}
draw_set_alpha(1);

if (ENEMY_DEBUG_PATHS) {
    draw_set_colour(c_aqua);
    draw_path(path, x, y, true);
    draw_set_colour(c_red);
	draw_set_alpha(0.5)
    draw_circle(x, y, path_profile.aggro_range, true);
	draw_set_alpha(1)
	draw_set_colour(c_white)
}