// =====================================================================
// Pathfinding.gml : A* over the BSP floor grid, in tile coordinates.
// Reads the grid from obj_bsp_controller.current_floor. Callers pass a
// cost profile, so each enemy type can prefer different routes.
// Moves are 4-directional, matching the BSP walls, so paths never cut
// wall corners.
// =====================================================================

#macro PATH_NO_COST    1000000000    // g-score of a cell not reached in this search
#macro PATH_MAX_NODES  2500    // default expansion budget per search (frame-time cap)

// The BSP floor grid of the current run, or undefined if none is loaded.
function path_get_grid() {
    if (!instance_exists(obj_bsp_controller)) return undefined;
    var _c = instance_find(obj_bsp_controller, 0);
    if (_c.current_floor == undefined) return undefined;
    return _c.current_floor.data.grid;
}

// Scratch grids are shared by every search. A search id marks which cells
// belong to the current search, so nothing has to be cleared between runs.
function path_init_scratch() {
    if (variable_global_exists("path_search_id")) return;
    global.path_search_id = 0;
    global.path_stamp  = ds_grid_create(BSP_MAP_W, BSP_MAP_H); // g-score valid this search
    global.path_closed = ds_grid_create(BSP_MAP_W, BSP_MAP_H); // expanded this search
    global.path_g      = ds_grid_create(BSP_MAP_W, BSP_MAP_H); // best known cost from start
    global.path_from   = ds_grid_create(BSP_MAP_W, BSP_MAP_H); // parent cell index
}

// True if the tile is inside the map and walkable.
function path_tile_open(_grid, _x, _y) {
    if (_x < 0 || _y < 0 || _x >= BSP_MAP_W || _y >= BSP_MAP_H) return false;
    return bsp_is_walkable(_grid[# _x, _y]);
}

// Cost of stepping onto a tile, taken from the caller's profile.
function path_step_cost(_tile, _profile) {
    switch (_tile) {
        case BSP_CORRIDOR: return _profile.cost_corridor;
        case BSP_DOOR:     return _profile.cost_door;
        default:           return _profile.cost_floor;
    }
}

// A* from (_sx, _sy) to (_gx, _gy), in tile coordinates.
// Returns an array of {x, y} tiles, excluding the start and ending at the goal.
// Returns [] if already there, or undefined if no route fits the budget.
function path_find(_sx, _sy, _gx, _gy, _profile) {
    var _grid = path_get_grid();
    if (_grid == undefined) return undefined;
    path_init_scratch();

    if (!path_tile_open(_grid, _sx, _sy) || !path_tile_open(_grid, _gx, _gy)) return undefined;
    if (_sx == _gx && _sy == _gy) return [];

    global.path_search_id += 1;
    var _id     = global.path_search_id;
    var _stamp  = global.path_stamp;
    var _closed = global.path_closed;
    var _g      = global.path_g;
    var _from   = global.path_from;

    // Smallest step cost keeps the heuristic admissible
    var _hmin = min(_profile.cost_floor, _profile.cost_corridor, _profile.cost_door);
    var _dx = [1, -1, 0, 0];
    var _dy = [0, 0, 1, -1];

    var _start = _sx + _sy * BSP_MAP_W;
    var _goal  = _gx + _gy * BSP_MAP_W;

    var _open = ds_priority_create();
    _stamp[# _sx, _sy] = _id;
    _g[# _sx, _sy] = 0;
    ds_priority_add(_open, _start, (abs(_sx - _gx) + abs(_sy - _gy)) * _hmin);

    var _found = false;
    var _expanded = 0;

    while (!ds_priority_empty(_open) && _expanded < _profile.max_nodes) {
        var _cur = ds_priority_delete_min(_open);
        var _cx = _cur mod BSP_MAP_W;
        var _cy = _cur div BSP_MAP_W;

        if (_closed[# _cx, _cy] == _id) continue;   // stale queue entry
        _closed[# _cx, _cy] = _id;
        _expanded++;

        if (_cur == _goal) { _found = true; break; }

        var _cg = _g[# _cx, _cy];
        for (var _d = 0; _d < 4; _d++) {
            var _nx = _cx + _dx[_d];
            var _ny = _cy + _dy[_d];
            if (!path_tile_open(_grid, _nx, _ny)) continue;
            if (_closed[# _nx, _ny] == _id) continue;

            var _ng  = _cg + path_step_cost(_grid[# _nx, _ny], _profile);
            var _old = PATH_NO_COST;
            if (_stamp[# _nx, _ny] == _id) _old = _g[# _nx, _ny];
            if (_ng < _old) {
                _stamp[# _nx, _ny] = _id;
                _g[# _nx, _ny] = _ng;
                _from[# _nx, _ny] = _cur;
                var _h = (abs(_nx - _gx) + abs(_ny - _gy)) * _hmin;
                ds_priority_add(_open, _nx + _ny * BSP_MAP_W, _ng + _h);
            }
        }
    }

    ds_priority_destroy(_open);
    if (!_found) return undefined;

    // Walk back from the goal to the start
    var _path = [];
    var _c = _goal;
    while (_c != _start) {
        var _px = _c mod BSP_MAP_W;
        var _py = _c div BSP_MAP_W;
        array_insert(_path, 0, { x: _px, y: _py });
        _c = _from[# _px, _py];
    }
    return _path;
}
