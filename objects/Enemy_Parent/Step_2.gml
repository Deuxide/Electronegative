// ---- Knockback: runs after the path has moved the enemy, so the path can't cancel it ----
if (kb_x != 0 || kb_y != 0) {
    var _kx = x + kb_x;
    var _ky = y + kb_y;
    if (enemy_box_open(_kx, y, sprite_index)) x = _kx; else kb_x = 0;
    if (enemy_box_open(x, _ky, sprite_index)) y = _ky; else kb_y = 0;
    kb_x *= (ENEMY_KB_DECAY + (weight/20));
    kb_y *= (ENEMY_KB_DECAY + (weight/20));
    if (point_distance(0, 0, kb_x, kb_y) < 0.05) {
        kb_x = 0;
        kb_y = 0;
    }
}