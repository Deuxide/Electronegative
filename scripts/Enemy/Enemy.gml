// =====================================================================
// Enemy.gml : enemy helpers. Planning and moving on the mp_grid,
// spawning, and the default traits. Enemy_Parent and its children use these.
// =====================================================================

#macro ENEMY_HALF         3       // half-size of the enemy box, px, used only for spawning
#macro ENEMY_SPAWN_COUNT  6       // enemies placed per floor
#macro ENEMY_SPAWN_CLEAR  96      // min px from the player start to a spawn point
#macro ENEMY_START_X      720     // player start in Main_Menu (Player_1)
#macro ENEMY_START_Y      400
#macro ENEMY_DEBUG_PATHS  false   // draw planned paths and aggro range

// Default traits. Children override fields in their own Create.
function enemy_default_profile() {
    return {
        repath_frames: 20,       // frames between chase repaths
        aggro_range: 120,        // px: start chasing when the player is this close
        wander_radius: 6,        // tiles around home used for wandering
        wait_min: 30,            // frames idle between wanders
        wait_max: 120,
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
    return path_tile_open(_grid, _l, _t) && path_tile_open(_grid, _r, _t)
        && path_tile_open(_grid, _l, _b) && path_tile_open(_grid, _r, _b);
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
