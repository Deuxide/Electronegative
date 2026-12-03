// =====================================================================
// Pathfinding.gml : navigation for enemies, built on GameMaker's mp_grid.
// obj_bsp_controller copies the BSP floor into one mp_grid per floor
// (path_build_mp_grid). Enemies plan with mp_grid_path and move with
// path_start, so they only walk through open tiles.
// =====================================================================

// The BSP floor grid of the current run, or undefined if none is loaded.
function path_get_grid() {
    if (!instance_exists(obj_bsp_controller)) return undefined;
    var _c = instance_find(obj_bsp_controller, 0);
    if (_c.current_floor == undefined) return undefined;
    return _c.current_floor.data.grid;
}

// The mp_grid navigation grid of the current run, or undefined if none is built.
function path_get_mp_grid() {
    if (!instance_exists(obj_bsp_controller)) return undefined;
    var _c = instance_find(obj_bsp_controller, 0);
    return _c.nav_grid;
}

// True if the tile is inside the map and walkable on the BSP floor grid.
function path_tile_open(_grid, _x, _y) {
    if (_x < 0 || _y < 0 || _x >= BSP_MAP_W || _y >= BSP_MAP_H) return false;
    return bsp_is_walkable(_grid[# _x, _y]);
}

// Builds an mp_grid from a BSP floor. Every tile that is not walkable is blocked.
function path_build_mp_grid(_floor_grid) {
    var _mp = mp_grid_create(0, 0, BSP_MAP_W, BSP_MAP_H, BSP_TILE, BSP_TILE);
    for (var _gx = 0; _gx < BSP_MAP_W; _gx++) {
        for (var _gy = 0; _gy < BSP_MAP_H; _gy++) {
            if (!bsp_is_walkable(_floor_grid[# _gx, _gy])) {
                mp_grid_add_cell(_mp, _gx, _gy);
            }
        }
    }
    return _mp;
}
