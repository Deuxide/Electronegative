// =====================================================================
// Enemy.gml : enemy helpers. Planning and moving on the mp_grid,
// spawning, and the default traits. Enemy_Parent and its children use these.
// =====================================================================

#macro ENEMY_HALF         3       // half-size of the enemy box, px, used only for spawning
#macro ENEMY_SPAWN_COUNT  64      // enemies placed per floor
#macro ENEMY_SPAWN_CLEAR  96      // min px from the player start to a spawn point
#macro ENEMY_START_X      720     // player start in Main_Menu (Player_1)
#macro ENEMY_START_Y      400
#macro ENEMY_DEBUG_PATHS  false   // draw planned paths and aggro range
#macro ENEMY_SEP_RADIUS  16      // px: enemies closer than this push each other apart
#macro ENEMY_SEP_PUSH    0.6     // max px per frame a separation push can move an enemy
#macro BURN_SPEED         1.5    // px per step while burning (fixed, ignores personality and slow)
#macro BURN_RUN_DIST      128      // px: longest single run while burning
#macro BURN_REPICK_FRAMES 30     // frames before a burning enemy picks a new run target anyway
#macro GAS_FLEE_RANGE    120     // px: gas closer than this makes an enemy run away from it
#macro BURN_SEEK_CHANCE    0.15   // chance a burning enemy's next run heads for the player, through the gas
#macro DAZZLE_SEEK_CHANCE  0.35   // same for a dazzled enemy (higher, so dazzled ones still get through)
#macro WANDER_MAX_FRAMES  600    // frames before a wander is ended anyway (about 10 s)

#macro DMG_POP_FRAMES    15    // frames between damage numbers (damage is grouped into one number)
#macro DMG_POP_LIFE      45    // frames a damage number lasts before it fades out
#macro DMG_POP_RISE      24    // px a damage number floats up over its life
#macro DMG_POP_OFF_X     4    // px right of the enemy's centre where the number starts
#macro DMG_POP_OFF_Y     4    // px above the enemy's centre where the number starts

#macro DEATH_SPIN_FRAMES   30   // frames a dying enemy takes to turn 90 degrees
#macro DEATH_HOLD_FRAMES   20   // frames it stays turned before it fades
#macro DEATH_FADE_FRAMES   30   // frames it takes to fade out before it is removed

#macro ENEMY_KB_FORCE   1.5     // px per step of knockback when an enemy takes damage
#macro ENEMY_KB_DECAY   0.7   // share of the knockback speed kept each step
#macro ENEMY_KB_MOVE    0.9 // what counts as moving

// Default traits. Children override fields in their own Create.
function enemy_default_profile() {
    return {
        repath_frames: 20,       // frames between chase repaths
        aggro_range: 120,        // px: start chasing when the player is this close
        wander_radius: 12,        // tiles around home used for wandering
        wait_min: 1,            // frames idle between wanders
        wait_max: 30,
        allow_diagonal: true     // diagonal moves on the navigation grid
    };
}

// Tile coordinates of a pixel position
function enemy_tile_x(_px) { return floor(_px / BSP_TILE); }
function enemy_tile_y(_py) { return floor(_py / BSP_TILE); }

// Pixel coordinate of a tile's centre
function enemy_tile_center(_t) { return _t * BSP_TILE + BSP_TILE / 2; }

// Box edges relative to the origin, taken from a sprite's bounding box.
// With no sprite, falls back to the fixed ENEMY_HALF square.
function enemy_box_offsets(_spr) {
    if (_spr == noone || _spr < 0) {
        return { l: -ENEMY_HALF, r: ENEMY_HALF - 1, t: -ENEMY_HALF, b: ENEMY_HALF - 1 };
    }
    var _ox = sprite_get_xoffset(_spr);
    var _oy = sprite_get_yoffset(_spr);
    return {
        l: sprite_get_bbox_left(_spr)   - _ox,
        r: sprite_get_bbox_right(_spr)  - _ox,
        t: sprite_get_bbox_top(_spr)    - _oy,
        b: sprite_get_bbox_bottom(_spr) - _oy
    };
}

// True if the enemy's box centred on (_x, _y) lies entirely on walkable floor.
// Used for spawning only. Movement follows the mp_grid instead.
function enemy_box_open(_x, _y, _spr) {
    var _grid = path_get_grid();
    if (_grid == undefined) return false;
    var _o = enemy_box_offsets(_spr);
    var _l = enemy_tile_x(_x + _o.l);
    var _r = enemy_tile_x(_x + _o.r);
    var _t = enemy_tile_y(_y + _o.t);
    var _b = enemy_tile_y(_y + _o.b);
    // Check every tile the box covers, not just the corners: a box wider than 8 px
    // can cross a one-tile wall with its corners still on floor
    for (var _tx = _l; _tx <= _r; _tx++) {
        for (var _ty = _t; _ty <= _b; _ty++) {
            if (!path_tile_open(_grid, _tx, _ty)) return false;
        }
    }
    return true;
}

// Per-enemy personality, rolled once in Create. Makes each enemy move a little differently.
//   speed_mult   : its own base speed (0.85-1.15 of spd)
//   wobble_*     : speed rises and falls over time while it moves
//   aim_jitter   : how far off the player it aims when chasing (px)
//   idle_mult    : how long it lingers between wanders
function enemy_roll_personality() {
    return {
        speed_mult:   random_range(0.85, 1.15),
        wobble_amp:   random_range(0, 0.25),
        wobble_rate:  random_range(0.0005, 0.0015),   // radians per ms, roughly 4-12 s per wave
        wobble_phase: random(2 * pi),
        aim_jitter:   random_range(6, 20),
        idle_mult:    random_range(0.6, 1.5)
    };
}

// Random offset (px) added to the chase target. Re-rolled at each repath.
function enemy_aim_offset(_pers) {
    var _a = random(360);
    var _r = random(_pers.aim_jitter);
    return { x: lengthdir_x(_r, _a), y: lengthdir_y(_r, _a) };
}

// Frames to linger before the next wander, scaled by this enemy's personality.
function enemy_idle_frames(_profile, _pers) {
    return floor(random_range(_profile.wait_min, _profile.wait_max) * _pers.idle_mult);
}

// Places _count instances of _obj on random floor tiles, away from the player start.
function enemy_spawn_on_floor(_obj, _count) {
    var _made = [];
    var _tries = 0;
    while (array_length(_made) < _count && _tries < _count * 200) {
        _tries++;
        var _px = enemy_tile_center(irandom(BSP_MAP_W - 1));
        var _py = enemy_tile_center(irandom(BSP_MAP_H - 1));
        if (!enemy_box_open(_px, _py, object_get_sprite(_obj))) continue;
        if (point_distance(_px, _py, ENEMY_START_X, ENEMY_START_Y) < ENEMY_SPAWN_CLEAR) continue;
        array_push(_made, instance_create_layer(_px, _py, BSP_LAYER, _obj));
    }
    return _made;
}

// Plans a path on the mp_grid from (_x, _y) to (_tx, _ty) in pixels and starts following it.
// Returns true if a route was found.
function enemy_path_to(_path_id, _x, _y, _tx, _ty, _spd, _diag) {
    var _mp = path_get_mp_grid();
    if (_mp == undefined) return false;
    var _ok = mp_grid_path(_mp, _path_id, _x, _y, _tx, _ty, _diag);
    if (_ok) path_start(_path_id, _spd, path_action_stop, false);
    return _ok;
}

// Direction (degrees) away from nearby gas, weighted so closer gas pushes harder.
// Returns -1 if no gas is in range. Other effects can use this too.
function enemy_gas_flee_dir(_x, _y, _range) {
    if (!variable_global_exists("spray_gas")) return -1;

    var _list = global.spray_gas;
    var _ax = 0;
    var _ay = 0;
    var _n = 0;
    for (var i = 0; i < array_length(_list); i++) {
        var _g = _list[i];
        var _d = point_distance(_x, _y, _g.x, _g.y);
        if (_d >= _range || _d < 0.01) continue;

        var _w = (_range - _d) / _range;
        _ax += (_x - _g.x) / _d * _w;
        _ay += (_y - _g.y) / _d * _w;
        _n++;
    }

    if (_n == 0 || (_ax == 0 && _ay == 0)) return -1;
    return point_direction(0, 0, _ax, _ay);
}

// Picks a run target and starts walking there. Usually away from gas. Sometimes straight at the player.
// Returns true if a route was found.
function enemy_pick_run(_path_id, _x, _y, _spd, _diag, _seek_chance = 0, _target = noone) {
    // Sometimes the run goes straight at the player, through the gas
    if (_target != noone && random(1) < _seek_chance) {
        if (enemy_path_to(_path_id, _x, _y, _target.x, _target.y, _spd, _diag)) return true;
    }

    var _flee = enemy_gas_flee_dir(_x, _y, GAS_FLEE_RANGE);

    for (var _try = 0; _try < 8; _try++) {
        var _a;
        if (_flee >= 0 && _try < 5) {
            _a = _flee + irandom_range(-35, 35);   // away from the gas, with some spread
        } else {
            _a = random(360);                       // no gas, or the gas direction is blocked
        }

        var _dist = irandom_range(48, BURN_RUN_DIST);
        var _tx = clamp(_x + lengthdir_x(_dist, _a), 0, room_width - 1);
        var _ty = clamp(_y + lengthdir_y(_dist, _a), 0, room_height - 1);
        if (enemy_path_to(_path_id, _x, _y, _tx, _ty, _spd, _diag)) return true;
    }
    return false;
}

// Starts a back-off: a path from (_x, _y) to a point about _dist px away from (_px, _py).
// Tries a few directions around straight away, in case some are blocked. Any path already
// running is stopped first, so a failed back-off leaves the enemy standing still.
// Returns true if a route was found.
function enemy_pick_backoff(_path_id, _x, _y, _px, _py, _spd, _diag, _dist) {
    path_end();
    var _away = point_direction(_px, _py, _x, _y);
    var _spread = [0, -35, 35, -70, 70];
    for (var i = 0; i < array_length(_spread); i++) {
        var _a = _away + _spread[i];
        var _tx = clamp(_x + lengthdir_x(_dist, _a), 0, room_width - 1);
        var _ty = clamp(_y + lengthdir_y(_dist, _a), 0, room_height - 1);
        if (enemy_path_to(_path_id, _x, _y, _tx, _ty, _spd, _diag)) return true;
    }
    return false;
}

// Picks a random tile near home that can be reached, and starts walking there. Returns true on success.
function enemy_pick_wander(_path_id, _x, _y, _home_tx, _home_ty, _spd, _profile) {
    var _grid = path_get_grid();
    if (_grid == undefined) return false;
    var _r = _profile.wander_radius;
    for (var _try = 0; _try < 8; _try++) {
        var _tx = clamp(_home_tx + irandom_range(-_r, _r), 0, BSP_MAP_W - 1);
        var _ty = clamp(_home_ty + irandom_range(-_r, _r), 0, BSP_MAP_H - 1);
        if (!path_tile_open(_grid, _tx, _ty)) continue;
        if (enemy_path_to(_path_id, _x, _y, enemy_tile_center(_tx), enemy_tile_center(_ty), _spd, _profile.allow_diagonal)) {
            return true;
        }
    }
    return false;
}
