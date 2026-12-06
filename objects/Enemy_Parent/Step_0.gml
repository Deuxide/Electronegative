// ---- Footsteps while walking (a dying enemy stops) ----
sfx_footstep_tick(id, !dying);

// ---- Effects: damage over time, timers, death ----
var _hp_before = hp;
if (!dying) status_update(id);   // no more damage-over-time once dead

// ---- Damage numbers and hit feedback (alive only): group damage into whole numbers ----
if (!dying) {
    dmg_acc += max(0, _hp_before - hp);
    dmg_timer++;
    if (dmg_timer >= DMG_POP_FRAMES && dmg_acc >= 1) {
        var _shown = ceil(dmg_acc);          // whole damage only, the fraction carries over
        array_push(dmg_pops, { val: _shown, age: 0 });
        dmg_acc -= _shown;
        dmg_timer = 0;

        // The number, the flash, the knockback and the hit sound all happen on the same frame
        flash_timer = 6;
        var _kd = random(360);
        kb_x = lengthdir_x(ENEMY_KB_FORCE / weight, _kd);
        kb_y = lengthdir_y(ENEMY_KB_FORCE / weight, _kd);
        sfx_play_on(id, SFX_ENEMY_HIT, 0.8, sfx_hit_pitch(_shown));
    }
}
for (var i = array_length(dmg_pops) - 1; i >= 0; i--) {
    dmg_pops[i].age++;
    if (dmg_pops[i].age >= DMG_POP_LIFE) array_delete(dmg_pops, i, 1);
}

// ---- Death: the first frame at 0 hp starts the spin. Then the enemy is removed. ----
if (hp <= 0 && !dying) {
    dying = true;
    dying_dir = choose(-90, 90);   // left or right, at random
    dying_frames = 0;
    path_end();
    state = "dead";

    // Small chance to drop a syringe where the enemy fell
    if (random(1) < DROP_SYRINGE_CHANCE) {
        instance_create_layer(x, y, BSP_LAYER, Syringe_Hp);
    }
}
if (dying) {
    dying_frames++;
    image_angle = dying_dir * min(1, dying_frames / DEATH_SPIN_FRAMES);
    // Spin, hold, then fade out, then remove
    var _fade_start = DEATH_SPIN_FRAMES + DEATH_HOLD_FRAMES;
    image_alpha = 1 - clamp((dying_frames - _fade_start) / DEATH_FADE_FRAMES, 0, 1);
    if (dying_frames >= _fade_start + DEATH_FADE_FRAMES) instance_destroy();
    exit;
}

// ---- Erratic walking: burning or dazzled enemies run around, away from gas when possible.
// Burning runs at BURN_SPEED. Dazzled walks at normal speed. Both override chasing.
var _burning = status_has(id, "burn");
var _erratic = _burning || status_has(id, "dazzle");
if (_erratic && state != "burn") {
    state = "burn";
    path_end();
    burn_timer = 0;          // pick a run right away
}
if (!_erratic && state == "burn") {
    state = "idle";
    path_end();
    wait_timer = 0;
}


// ---- Sense: chase while the nearest player is in aggro range ----
var _p = instance_nearest(x, y, Player_Parent);
var _sees = !_burning && (_p != noone) && (point_distance(x, y, _p.x, _p.y) <= path_profile.aggro_range)
    && !status_has(id, "dazzle");   // dazzled enemies can't chase

if (_sees && state != "chase" && state != "retreat") {   // a child's back-off is not cut short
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
var _spd_now = _burning ? BURN_SPEED : spd * personality.speed_mult * status_slow_mult(id);   // burning: fixed speed

// ---- Think and move ----
var _kb_on = (abs(kb_x) >= ENEMY_KB_MOVE || abs(kb_y) >= ENEMY_KB_MOVE);
if (_kb_on) {
    if (path_index != -1) path_end();
} else if (state == "burn") {
    // A run ends when the path reaches its target. Pick the next run then, or when the timer runs out.
    var _moving = path_speed > 0 && path_position < 1;
    var _run_ended = burn_moving && !_moving;
    burn_moving = _moving;
    burn_timer--;
    if (_run_ended || burn_timer <= 0) {
        var _seek = _burning ? BURN_SEEK_CHANCE : DAZZLE_SEEK_CHANCE;
        burn_timer = enemy_pick_run(path, x, y, _spd_now, path_profile.allow_diagonal, _seek, _p) ? BURN_REPICK_FRAMES : 10;
    }
} else if (state == "chase") {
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
    // A wander ends when its path finishes (path_position 1 or speed 0), or after a time limit
    if (state == "wander") {
        wander_frames++;
        var _done = (path_speed == 0) || (path_position >= 1) || (wander_frames > WANDER_MAX_FRAMES);
        if (_done) {
            path_end();
            state = "idle";
            wait_timer = enemy_idle_frames(path_profile, personality);
        }
    }
    if (state == "idle") {
        wait_timer--;
        if (wait_timer <= 0) {
            var _ok = enemy_pick_wander(path, x, y, enemy_tile_x(home_x), enemy_tile_y(home_y), _spd_now, path_profile);
            if (_ok) {
                state = "wander";
                wander_frames = 0;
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

// ---- Separation: push away from nearby enemies so they form a crowd, not one blob ----
_push_x = 0;
_push_y = 0;
with (Enemy_Parent) {
    if (id != other.id) {
        var _d = point_distance(x, y, other.x, other.y);
        if (_d < ENEMY_SEP_RADIUS && _d > 0.01) {
            // Closer neighbours push harder
            var _k = (ENEMY_SEP_RADIUS - _d) / ENEMY_SEP_RADIUS;
            other._push_x += (other.x - x) / _d * _k;
            other._push_y += (other.y - y) / _d * _k;
        }
    }
}

var _plen = point_distance(0, 0, _push_x, _push_y);
if (_plen > 0) {
    var _step = min(_plen, ENEMY_SEP_PUSH);
    var _nx = x + _push_x / _plen * _step;
    var _ny = y + _push_y / _plen * _step;
    // Only move where the box still fits on the floor (no pushing into walls)
    if (enemy_box_open(_nx, y, sprite_index)) x = _nx;
    if (enemy_box_open(x, _ny, sprite_index)) y = _ny;
}