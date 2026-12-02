// =====================================================================
// Enemy.gml : enemy helpers. Box-on-floor test, spawning, default
// pathing profile. Enemy_Parent and its children use these.
// Enemies move on the BSP tile grid instead of move_and_collide, so they
// need no sprite and follow the same walls the path search uses.
// =====================================================================

#macro ENEMY_HALF         3       // half-size of the enemy box, px (6 px box fits a 16 px hallway)
#macro ENEMY_SPAWN_COUNT  6       // enemies placed per floor
#macro ENEMY_SPAWN_CLEAR  96      // min px from the player start to a spawn point
#macro ENEMY_START_X      720     // player start in Main_Menu (Player_1)
#macro ENEMY_START_Y      400
#macro ENEMY_DEBUG_PATHS  false   // draw planned paths and aggro range

// Default pathing traits. Children override fields in their own Create.
function enemy_default_profile() {
    return {
        max_nodes: PATH_MAX_NODES,   // search budget per path
        repath_frames: 20,           // frames between chase repaths
        cost_floor: 1,               // cost to step onto a room tile
        cost_corridor: 1,            // cost to step onto a hallway tile
        cost_door: 1,                // cost to step onto a doorway
        allow_diagonal: true,        // 8-direction moves, never past a wall corner
        aggro_range: 120,            // px: start chasing when the player is this close
        wander_radius: 6,            // tiles around home used for wandering
        wait_min: 30,                // frames idle between wanders
        wait_max: 120
    };
}

// Tile coordinates of a pixel position
function enemy_tile_x(_px) { return floor(_px / BSP_TILE); }
function enemy_tile_y(_py) { return floor(_py / BSP_TILE); }

// Pixel coordinate of a tile's centre
function enemy_tile_center(_t) { return _t * BSP_TILE + BSP_TILE / 2; }

// Box edges relative to the origin, taken from the sprite's bounding box.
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

// True if the enemy's sprite box centred on (_x, _y) lies entirely on walkable floor.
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

// Picks a random reachable tile near home and returns the path to it, or undefined.
function enemy_pick_wander(_sx, _sy, _home_x, _home_y, _profile) {
    var _r = _profile.wander_radius;
    for (var _try = 0; _try < 8; _try++) {
        var _tx = clamp(_home_x + irandom_range(-_r, _r), 0, BSP_MAP_W - 1);
        var _ty = clamp(_home_y + irandom_range(-_r, _r), 0, BSP_MAP_H - 1);
        var _p = path_find(_sx, _sy, _tx, _ty, _profile);
        if (_p != undefined && array_length(_p) > 0) return _p;
    }
    return undefined;
}