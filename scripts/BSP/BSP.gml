// =====================================================================
// scr_bsp.gml : BSP lab floor generator (1536 x 864 room, 8 px grid)
// Some splits get a hallway, the rest share a wall. Long hallways are wide.
// =====================================================================

// ---- Grid / map ----
#macro BSP_TILE            8
#macro BSP_MAP_W           room_width / 8         // 1536 / 8 | 384 | 192
#macro BSP_MAP_H           room_height / 8         // 864 / 8  | 216 | 108

// ---- Tile types ----
#macro BSP_VOID            0
#macro BSP_WALL            1
#macro BSP_FLOOR           2
#macro BSP_CORRIDOR        3           // hallway strips
#macro BSP_DOOR            4

// ---- Partition tuning (tiles) ----
#macro BSP_MIN_LEAF        10          // min region size incl. walls (room = 8 tiles)
#macro BSP_MAX_DEPTH       8
#macro BSP_AREA_NEVER      150         // regions smaller than this never split
#macro BSP_AREA_ALWAYS     1200        // regions larger than this always split
#macro BSP_HALL_CHANCE       0.9       // hallway chance at levels 0..BSP_HALL_MAX_LEVEL
#macro BSP_HALL_MAX_LEVEL    3         // deepest tree level that gets normal hallways
#macro BSP_HALL_CHANCE_DEEP  0      // hallway chance below that level (set to 0 for none)
#macro BSP_CORRIDOR_W      4           // normal hallway width (16 px)
#macro BSP_WIDE_CORRIDOR_W 6           // long hallways (32 px)
#macro BSP_WIDE_RATIO      0.7         // hallway length / map length on its axis to count as long
#macro BSP_DOOR_W          3           // doorway width (16 px)
#macro BSP_LOOP_CHANCE     0.1        // chance of an extra doorway per split
#macro BSP_CUT_LO          0.2         // cut range as a fraction of the span
#macro BSP_CUT_HI          0.8
#macro BSP_OPEN_DEPTH   3              // max wall tiles to punch through at a hallway end

// ---- Quality checks ----
#macro BSP_MIN_ROOMS      20
#macro BSP_MAX_ROOMS      90
#macro BSP_MAX_ASPECT     4            // max(w,h)/min(w,h) per room
#macro BSP_MAX_ATTEMPTS   20

// ---- Instance objects ----
#macro BSP_OBJ_WALL       obj_bsp_wall
#macro BSP_OBJ_WALL_H      obj_bsp_wall_h
#macro BSP_WALL_H_SPILL    8           // extra px the horizontal sprite extends past its row
#macro BSP_WALL_H_SPILL_DOWN true      // true: front face spills into the row below; false: into the row above
#macro BSP_WALL_H_ORIGIN_Y  8          // origin's y from the sprite top: 8 for middle-left, 0 for top-left
#macro BSP_OBJ_FLOOR      obj_bsp_floor
#macro BSP_OBJ_CORRIDOR   obj_bsp_floor
#macro BSP_OBJ_DOOR       obj_bsp_door
#macro BSP_LAYER          "Objects"

// =====================================================================
// Partition node
// With a hallway: children sit on either side of the hallway strip.
// Without one: children share a 1-tile wall at split_pos.
// =====================================================================
function BspNode(_x, _y, _w, _h, _level) constructor {
    x = _x;
    y = _y;
    w = _w;
    h = _h;
    level = _level;
    split_dir = -1;        // 0 = vertical cut, 1 = horizontal cut
    split_pos = -1;        // shared-wall column/row (only when there is no hallway)
    child_a = undefined;   // left or top
    child_b = undefined;   // right or bottom
    corridor = undefined;  // { x, y, w, h } hallway rect, or undefined for shared walls
    leaf_rect = undefined; // leaves only: { x, y, w, h } floor rectangle
}

// =====================================================================
// Cut plan for one direction. Returns whether the split fits, plus the
// valid range for the cut offset k (size of child_a, before any hallway).
// dir: 0 = vertical cut, 1 = horizontal cut
// =====================================================================
function bsp_cut_plan(node, dir, hall) {
    var size    = (dir == 0) ? node.w : node.h;   // axis being cut
    var along   = (dir == 0) ? node.h : node.w;   // length of a hallway on this cut
    var map_len = (dir == 0) ? BSP_MAP_H : BSP_MAP_W;

    var W = 0;
    if (hall) {
        var hall_len = along - 2;                 // hallways are inset 1 tile at each end
        W = (hall_len >= BSP_WIDE_RATIO * map_len) ? BSP_WIDE_CORRIDOR_W : BSP_CORRIDOR_W;
    }

    // Shared wall: child_a gets one extra column (its own wall is the shared one)
    var off = hall ? 0 : 1;
    var lo = max(BSP_MIN_LEAF - off, floor(size * BSP_CUT_LO));
    var hi = min(size - W - BSP_MIN_LEAF, ceil(size * BSP_CUT_HI));

    return { ok: lo <= hi, dir: dir, hall: hall, W: W, lo: lo, hi: hi };
}


// =====================================================================
// Recursive split
// Stopping is area-based: big regions always split, small ones never,
// and mid-sized ones split with a chance that falls off as they shrink.
// Hallways are common near the top of the tree and rare below
// BSP_HALL_MAX_LEVEL.
// =====================================================================
function bsp_split(node, hallways) {
    if (node.level >= BSP_MAX_DEPTH) return;

    var area = node.w * node.h;
    if (area < BSP_AREA_NEVER) return;
    if (area < BSP_AREA_ALWAYS) {
        var p = (area - BSP_AREA_NEVER) / (BSP_AREA_ALWAYS - BSP_AREA_NEVER);
        if (random(1) > p) return;
    }

    // Preferred direction from aspect ratio, randomized when near square
    var pref;
    if (node.w > node.h * 1.25)      pref = 0;
    else if (node.h > node.w * 1.25) pref = 1;
    else                             pref = irandom(1);

    // Hallway chance depends on how deep this node is
    var hall_chance = (node.level <= BSP_HALL_MAX_LEVEL) ? BSP_HALL_CHANCE : BSP_HALL_CHANCE_DEEP;
    var want_hall = (random(1) < hall_chance);

    // Try the preferred direction first, then the other.
    // Fallbacks only drop a hallway, never add one, so the depth rule holds.
    var plan = bsp_cut_plan(node, pref, want_hall);
    if (!plan.ok) plan = bsp_cut_plan(node, 1 - pref, want_hall);
    if (!plan.ok && want_hall) plan = bsp_cut_plan(node, pref, false);
    if (!plan.ok && want_hall) plan = bsp_cut_plan(node, 1 - pref, false);
    if (!plan.ok) return;

    var dir = plan.dir;
    var k = irandom_range(plan.lo, plan.hi);

    if (dir == 0) {
        node.split_dir = 0;
        if (plan.hall) {
            var cx = node.x + k;
            node.corridor = { x: cx, y: node.y + 1, w: plan.W, h: node.h - 2, vertical: true };
            array_push(hallways, node.corridor);
            node.child_a = new BspNode(node.x, node.y, k, node.h, node.level + 1);
            node.child_b = new BspNode(cx + plan.W, node.y, node.w - k - plan.W, node.h, node.level + 1);
        } else {
            node.split_pos = node.x + k;
            node.child_a = new BspNode(node.x, node.y, k + 1, node.h, node.level + 1);
            node.child_b = new BspNode(node.x + k, node.y, node.w - k, node.h, node.level + 1);
        }
    } else {
        node.split_dir = 1;
        if (plan.hall) {
            var cy = node.y + k;
            node.corridor = { x: node.x + 1, y: cy, w: node.w - 2, h: plan.W, vertical: false };
            array_push(hallways, node.corridor);
            node.child_a = new BspNode(node.x, node.y, node.w, k, node.level + 1);
            node.child_b = new BspNode(node.x, cy + plan.W, node.w, node.h - k - plan.W, node.level + 1);
        } else {
            node.split_pos = node.y + k;
            node.child_a = new BspNode(node.x, node.y, node.w, k + 1, node.level + 1);
            node.child_b = new BspNode(node.x, node.y + k, node.w, node.h - k, node.level + 1);
        }
    }

    bsp_split(node.child_a, hallways);
    bsp_split(node.child_b, hallways);
}

// Each leaf becomes a room: its region minus the 1-tile wall on every side.
function bsp_collect_rooms(node, out) {
    if (node.child_a == undefined) {
        node.leaf_rect = { x: node.x + 1, y: node.y + 1, w: node.w - 2, h: node.h - 2 };
        array_push(out, node.leaf_rect);
        return;
    }
    bsp_collect_rooms(node.child_a, out);
    bsp_collect_rooms(node.child_b, out);
}

// =====================================================================
// Edge leaves: all leaves in a subtree that touch one side of its region.
// side: 0 = left, 1 = right, 2 = top, 3 = bottom
// =====================================================================
function bsp_edge_leaves(node, side, out) {
    if (node.child_a == undefined) {
        array_push(out, node);
        return out;
    }

    var vertical = (node.split_dir == 0);

    if (vertical && side == 0)  { bsp_edge_leaves(node.child_a, side, out); return out; }
    if (vertical && side == 1)  { bsp_edge_leaves(node.child_b, side, out); return out; }
    if (!vertical && side == 2) { bsp_edge_leaves(node.child_a, side, out); return out; }
    if (!vertical && side == 3) { bsp_edge_leaves(node.child_b, side, out); return out; }

    // Side runs along the split line, so both children touch it
    bsp_edge_leaves(node.child_a, side, out);
    bsp_edge_leaves(node.child_b, side, out);
    return out;
}

// =====================================================================
// Grid helpers
// =====================================================================
function bsp_fill_rect(grid, x, y, w, h, value) {
    for (var fx = x; fx < x + w; fx++) {
        for (var fy = y; fy < y + h; fy++) {
            grid[# fx, fy] = value;
        }
    }
}

function bsp_rect_is(grid, x, y, w, h, value) {
    for (var fx = x; fx < x + w; fx++) {
        for (var fy = y; fy < y + h; fy++) {
            if (grid[# fx, fy] != value) return false;
        }
    }
    return true;
}

// Carves a doorway through a wall line. Returns false if the cells are not wall.
function bsp_try_door(ctx, wall_pos, start, vertical) {
    var dx, dy, dw, dh;
    if (vertical) { dx = wall_pos; dy = start;    dw = 1;         dh = BSP_DOOR_W; }
    else          { dx = start;    dy = wall_pos; dw = BSP_DOOR_W; dh = 1; }

    if (!bsp_rect_is(ctx.grid, dx, dy, dw, dh, BSP_WALL)) return false;

    bsp_fill_rect(ctx.grid, dx, dy, dw, dh, BSP_DOOR);
    array_push(ctx.doors, { x: dx, y: dy, w: dw, h: dh });
    return true;
}

// Places one doorway at a random position inside a random valid span.
function bsp_place_door(spans, wall_pos, vertical, ctx) {
    if (array_length(spans) == 0) return false;
    var sp = spans[irandom(array_length(spans) - 1)];
    var start = irandom_range(sp.lo, sp.hi - BSP_DOOR_W);
    return bsp_try_door(ctx, wall_pos, start, vertical);
}

// =====================================================================
// Connectivity. Bottom-up, so every subtree is connected before its
// parent joins it. Each split connects its two children either through a
// hallway (doorways on both sides) or through a shared wall (doorways
// through the wall).
// =====================================================================

// Overlap of each edge room with a span (rows for a vertical cut, columns
// for a horizontal one). Only spans that fit a doorway count.
function bsp_overlap_spans(ra, rb, vertical, out) {
    var lo, hi;
    if (vertical) {
        lo = max(ra.y, rb.y);
        hi = min(ra.y + ra.h, rb.y + rb.h);
    } else {
        lo = max(ra.x, rb.x);
        hi = min(ra.x + ra.w, rb.x + rb.w);
    }
    if (hi - lo >= BSP_DOOR_W) array_push(out, { lo: lo, hi: hi });
    return out;
}

// Same as above but against a hallway rectangle instead of another room.
function bsp_door_spans(leaves, vertical, c) {
    var spans = [];
    for (var i = 0; i < array_length(leaves); i++) {
        var r = leaves[i].leaf_rect;
        var lo, hi;
        if (vertical) {
            lo = max(r.y, c.y);
            hi = min(r.y + r.h, c.y + c.h);
        } else {
            lo = max(r.x, c.x);
            hi = min(r.x + r.w, c.x + c.w);
        }
        if (hi - lo >= BSP_DOOR_W) array_push(spans, { lo: lo, hi: hi });
    }
    return spans;
}

// Split with a hallway: doorways from both sides into the hallway
function bsp_connect_hallway(node, leaves_a, leaves_b, vertical, ctx) {
    var c = node.corridor;

    var wall_a = vertical ? c.x - 1 : c.y - 1;
    var wall_b = vertical ? c.x + c.w : c.y + c.h;

    var spans_a = bsp_door_spans(leaves_a, vertical, c);
    var spans_b = bsp_door_spans(leaves_b, vertical, c);

    // One required doorway from each side into the hallway
    if (!bsp_place_door(spans_a, wall_a, vertical, ctx)) { ctx.failed = true; return; }
    if (!bsp_place_door(spans_b, wall_b, vertical, ctx)) { ctx.failed = true; return; }

    // Optional extra doorway on one side for loops
    if (random(1) < BSP_LOOP_CHANCE) {
        if (random(1) < 0.5) bsp_place_door(spans_a, wall_a, vertical, ctx);
        else                 bsp_place_door(spans_b, wall_b, vertical, ctx);
    }
}

// Split with a shared wall: doorways straight through the wall between
// room pairs whose floors overlap
function bsp_connect_shared(node, leaves_a, leaves_b, vertical, ctx) {
    var wall = node.split_pos;

    var spans = [];
    for (var i = 0; i < array_length(leaves_a); i++) {
        for (var j = 0; j < array_length(leaves_b); j++) {
            bsp_overlap_spans(leaves_a[i].leaf_rect, leaves_b[j].leaf_rect, vertical, spans);
        }
    }

    if (array_length(spans) == 0) {
        ctx.failed = true;
        return;
    }

    if (!bsp_place_door(spans, wall, vertical, ctx)) { ctx.failed = true; return; }

    if (random(1) < BSP_LOOP_CHANCE) bsp_place_door(spans, wall, vertical, ctx);
}

function bsp_connect_split(node, ctx) {
    var vertical = (node.split_dir == 0);

    var leaves_a = bsp_edge_leaves(node.child_a, vertical ? 1 : 3, []);
    var leaves_b = bsp_edge_leaves(node.child_b, vertical ? 0 : 2, []);

    if (node.corridor != undefined) {
        bsp_connect_hallway(node, leaves_a, leaves_b, vertical, ctx);
    } else {
        bsp_connect_shared(node, leaves_a, leaves_b, vertical, ctx);
    }
}

function bsp_connect_tree(node, ctx) {
    if (node.child_a == undefined) return;
    bsp_connect_tree(node.child_a, ctx);
    bsp_connect_tree(node.child_b, ctx);
    bsp_connect_split(node, ctx);
}

// =====================================================================
// Floor generation
// =====================================================================

// One attempt. Returns undefined if connectivity failed.
function bsp_generate_once(seed) {
    random_set_seed(seed);

    var grid = ds_grid_create(BSP_MAP_W, BSP_MAP_H);
    ds_grid_clear(grid, BSP_WALL);

    var root = new BspNode(0, 0, BSP_MAP_W, BSP_MAP_H, 0);
    var hallways = [];
    bsp_split(root, hallways);

    var rooms = [];
    bsp_collect_rooms(root, rooms);

    // Hallways first, then rooms. They never overlap.
    for (var ci = 0; ci < array_length(hallways); ci++) {
        var cr = hallways[ci];
        bsp_fill_rect(grid, cr.x, cr.y, cr.w, cr.h, BSP_CORRIDOR);
    }
    for (var i = 0; i < array_length(rooms); i++) {
        var r = rooms[i];
        bsp_fill_rect(grid, r.x, r.y, r.w, r.h, BSP_FLOOR);
    }

    var ctx = { grid: grid, doors: [], failed: false };
    bsp_connect_tree(root, ctx);

    if (ctx.failed) {
        ds_grid_destroy(grid);
        return undefined;
    }

    // Open hallway ends last, so they don't overwrite any doorway
    bsp_open_hallway_ends(hallways, grid);

    return { seed: seed, grid: grid, rooms: rooms, doors: ctx.doors, hallways: hallways };
}

// =====================================================================
// Flood fill and walkability
// =====================================================================
function bsp_is_walkable(t) {
    return (t == BSP_FLOOR || t == BSP_DOOR || t == BSP_CORRIDOR);
}

function bsp_walkable_count(grid) {
    var n = 0;
    var gw = ds_grid_width(grid);
    var gh = ds_grid_height(grid);
    for (var gx = 0; gx < gw; gx++) {
        for (var gy = 0; gy < gh; gy++) {
            if (bsp_is_walkable(grid[# gx, gy])) n++;
        }
    }
    return n;
}

function bsp_flood_count(grid, sx, sy) {
    var gw = ds_grid_width(grid);
    var gh = ds_grid_height(grid);
    var seen = ds_grid_create(gw, gh);
    ds_grid_clear(seen, false);

    var q = ds_queue_create();
    var dxs = [1, -1, 0, 0];
    var dys = [0, 0, 1, -1];
    var count = 0;

    seen[# sx, sy] = true;
    ds_queue_enqueue(q, sx + sy * gw);

    while (!ds_queue_empty(q)) {
        var cur = ds_queue_dequeue(q);
        var cx = cur mod gw;
        var cy = cur div gw;
        count++;

        for (var d = 0; d < 4; d++) {
            var nx = cx + dxs[d];
            var ny = cy + dys[d];
            if (nx < 0 || ny < 0 || nx >= gw || ny >= gh) continue;
            if (seen[# nx, ny]) continue;
            if (!bsp_is_walkable(grid[# nx, ny])) continue;
            seen[# nx, ny] = true;
            ds_queue_enqueue(q, nx + ny * gw);
        }
    }

    ds_queue_destroy(q);
    ds_grid_destroy(seen);
    return count;
}

// Quality checks: room count, room proportions, full connectivity
function bsp_floor_passes(f) {
    var n = array_length(f.rooms);
    if (n < BSP_MIN_ROOMS || n > BSP_MAX_ROOMS) return false;

    for (var i = 0; i < n; i++) {
        var r = f.rooms[i];
        var ratio = max(r.w, r.h) / min(r.w, r.h);
        if (ratio > BSP_MAX_ASPECT) return false;
    }

    var start = f.rooms[0];
    var reached = bsp_flood_count(f.grid, start.x + start.w div 2, start.y + start.h div 2);
    return reached == bsp_walkable_count(f.grid);
}

// Public entry point. Tries seed, seed+1, ... and returns the first floor
// that passes. Falls back to the first connected floor if none pass.
// Returns undefined only if nothing connected.
function bsp_generate_floor(seed) {
    var fallback = undefined;

    for (var attempt = 0; attempt < BSP_MAX_ATTEMPTS; attempt++) {
        var candidate = bsp_generate_once(seed + attempt);
        if (candidate == undefined) continue;

        if (bsp_floor_passes(candidate)) {
            if (fallback != undefined) ds_grid_destroy(fallback.grid);
            candidate.base_seed = seed;
            return candidate;
        }

        if (fallback == undefined) {
            fallback = candidate;
        } else {
            ds_grid_destroy(candidate.grid);
        }
    }

    if (fallback != undefined) fallback.base_seed = seed;
    return fallback;
}

// Horizontal pieces are 16px tall, so their position accounts for the
// origin offset and the spill direction. The collision box is unaffected.
function bsp_place_piece(obj, gx, gy, rw, rh, is_h, layer_name) {
    var px = gx * BSP_TILE;
    var py = gy * BSP_TILE;
    if (is_h) {
        if (!BSP_WALL_H_SPILL_DOWN) py -= BSP_WALL_H_SPILL;
        py += BSP_WALL_H_ORIGIN_Y;
    }
    var inst = instance_create_layer(px, py, layer_name, obj);
    inst.image_xscale = rw;
    inst.image_yscale = rh;
    return inst;
}

// =====================================================================
// Spawning stretched 8x8 objects
// Adjacent cells of the same type are merged into rectangles.
// Walls: a top corner (wall with a wall below it) belongs to the vertical
// wall running down from it, so horizontal runs stop before it:
//     |--------|  not  ----------
// Single-row runs use the horizontal 8x16 object (obj_index_h).
// A vertical run with an opening directly below is shortened by one tile,
// and its last tile is capped with a horizontal piece.
// =====================================================================

// A wall cell with another wall directly below it is a top corner.
function bsp_is_top_corner(grid, gx, gy) {
    if (gy + 1 >= ds_grid_height(grid)) return false;
    return grid[# gx, gy] == BSP_WALL && grid[# gx, gy + 1] == BSP_WALL;
}

// Emits a vertical run of rh tiles at column gx, starting at row gy.
// If the run has an opening below, the last tile becomes a horizontal cap.
function bsp_emit_vertical(made, obj, obj_h, grid, gx, gy, rh, layer_name) {
    var gh = ds_grid_height(grid);
    var open_below = (obj_h != undefined) && (gy + rh < gh) && bsp_is_walkable(grid[# gx, gy + rh]);

    if (open_below && rh >= 2) {
        array_push(made, bsp_place_piece(obj,   gx, gy,           1, rh - 1, false, layer_name));
        array_push(made, bsp_place_piece(obj_h, gx, gy + rh - 1,  1, 1,      true,  layer_name));
    } else {
        array_push(made, bsp_place_piece(obj, gx, gy, 1, rh, false, layer_name));
    }
}

function bsp_spawn_rects(grid, tile_value, obj_index, layer_name, obj_index_h) {
    var gw = ds_grid_width(grid);
    var gh = ds_grid_height(grid);
    var seen = ds_grid_create(gw, gh);
    ds_grid_clear(seen, false);
    var made = [];

    var is_wall = (tile_value == BSP_WALL);
    var use_h = (obj_index_h != undefined) && is_wall;

    for (var gy = 0; gy < gh; gy++) {
        for (var gx = 0; gx < gw; gx++) {
            if (seen[# gx, gy] || grid[# gx, gy] != tile_value) continue;

            // Top corner: the vertical wall runs down from here
            if (use_h && bsp_is_top_corner(grid, gx, gy)) {
                var vrh = 1;
                while (gy + vrh < gh && !seen[# gx, gy + vrh] && grid[# gx, gy + vrh] == BSP_WALL) vrh++;
                for (var vy = gy; vy < gy + vrh; vy++) seen[# gx, vy] = true;
                bsp_emit_vertical(made, obj_index, obj_index_h, grid, gx, gy, vrh, layer_name);
                continue;
            }

            // Grow right, stopping before a top corner
            var rw = 1;
            while (gx + rw < gw
                && !seen[# gx + rw, gy]
                && grid[# gx + rw, gy] == tile_value
                && !(use_h && bsp_is_top_corner(grid, gx + rw, gy))) {
                rw++;
            }

            // Grow down while every cell in the next row matches
            var rh = 1;
            var grow = true;
            while (grow && gy + rh < gh) {
                for (var ix = 0; ix < rw; ix++) {
                    if (seen[# gx + ix, gy + rh] || grid[# gx + ix, gy + rh] != tile_value) {
                        grow = false;
                        break;
                    }
                }
                if (grow) rh++;
            }

            // Mark covered cells
            for (var my = gy; my < gy + rh; my++) {
                for (var mx = gx; mx < gx + rw; mx++) {
                    seen[# mx, my] = true;
                }
            }

            // Single-row run: horizontal 8x16 piece
            if (use_h && rh == 1) {
                array_push(made, bsp_place_piece(obj_index_h, gx, gy, rw, 1, true, layer_name));
                continue;
            }

            // Single-column run: vertical piece (with cap if there is an opening)
            if (use_h && rw == 1) {
                bsp_emit_vertical(made, obj_index, obj_index_h, grid, gx, gy, rh, layer_name);
                continue;
            }

            // Everything else: stretched 8x8
            array_push(made, bsp_place_piece(obj_index, gx, gy, rw, rh, false, layer_name));
        }
    }

    ds_grid_destroy(seen);
    return made;
}

function bsp_append_list(dst, src) {
    for (var i = 0; i < array_length(src); i++) {
        array_push(dst, src[i]);
    }
}


// Gives each instance a random frame and freezes its animation.
// Single-frame sprites always get frame 0.
// Spawns one unscaled 8x8 instance per cell (no merging, no stretching),
// so the texture keeps its native size. Each cell gets a random frame.
function bsp_spawn_cells(grid, tile_value, obj_index, layer_name) {
    var gw = ds_grid_width(grid);
    var gh = ds_grid_height(grid);
    var made = [];

    for (var gy = 0; gy < gh; gy++) {
        for (var gx = 0; gx < gw; gx++) {
            if (grid[# gx, gy] != tile_value) continue;

            var inst = instance_create_layer(gx * BSP_TILE, gy * BSP_TILE, layer_name, obj_index);
            inst.image_speed = 0;
            inst.image_index = irandom(sprite_get_number(inst.sprite_index) - 1);
            array_push(made, inst);
        }
    }

    return made;
}

// =====================================================================
// Loot
// Loot_0 (8x8) and Loot_1 (16x16) are placed only inside rooms, on tiles
// next to a wall. Room middles are never used. Loot keeps clear of doorways
// so no entrance gets blocked.
// =====================================================================
#macro BSP_OBJ_LOOT_0        Loot_0
#macro BSP_OBJ_LOOT_1        Loot_1
#macro BSP_LOOT_0_SIZE       1           // tiles per side (8 px)
#macro BSP_LOOT_1_SIZE       2           // tiles per side (16 px)
#macro BSP_LOOT_WALL_DIST    1           // every tile of a loot piece must be within this many tiles of a wall
#macro BSP_LOOT_DOOR_CLEAR   3           // tiles kept free around each doorway
#macro BSP_LOOT_0_MIN       2           // Loot_0 per room (min..max)
#macro BSP_LOOT_0_MAX       10
#macro BSP_LOOT_1_MIN       0           // Loot_1 per room (min..max)
#macro BSP_LOOT_1_MAX       3
#macro BSP_LOOT_SELECT_DIST 10          // px from player to loot before its selection box shows
#macro BSP_LOOT_TOP_CLEAR   1           // empty rows under the top wall: horizontal wall sprites spill down into the first room row

// Distance in tiles from a room cell to the nearest room wall.
// 0 = touching the wall.
function bsp_loot_edge_dist(r, gx, gy) {
    return min(gx - r.x, r.x + r.w - 1 - gx, gy - r.y, r.y + r.h - 1 - gy);
}

// True if a square piece of s tiles anchored at (gx, gy) can go here:
// it stays off the top wall's spill row, every tile is near a wall, and the
// piece stays clear of all doorways.
function bsp_loot_fits(r, gx, gy, s, doors) {
    if (gy < r.y + BSP_LOOT_TOP_CLEAR) return false;

    for (var dx = 0; dx < s; dx++) {
        for (var dy = 0; dy < s; dy++) {
            if (bsp_loot_edge_dist(r, gx + dx, gy + dy) > BSP_LOOT_WALL_DIST) return false;
        }
    }

    for (var i = 0; i < array_length(doors); i++) {
        var d = doors[i];
        if (gx < d.x + d.w + BSP_LOOT_DOOR_CLEAR && gx + s > d.x - BSP_LOOT_DOOR_CLEAR
         && gy < d.y + d.h + BSP_LOOT_DOOR_CLEAR && gy + s > d.y - BSP_LOOT_DOOR_CLEAR) {
            return false;
        }
    }
    return true;
}

function bsp_loot_area_free(occ, gx, gy, s) {
    for (var dx = 0; dx < s; dx++) {
        for (var dy = 0; dy < s; dy++) {
            if (occ[# gx + dx, gy + dy]) return false;
        }
    }
    return true;
}

function bsp_loot_mark(occ, gx, gy, s) {
    for (var dx = 0; dx < s; dx++) {
        for (var dy = 0; dy < s; dy++) {
            occ[# gx + dx, gy + dy] = true;
        }
    }
}

// Places up to `count` pieces of size s in one room. Candidates are picked at
// random and skipped if they now overlap an earlier piece.
function bsp_loot_fill_room(r, s, count, obj, occ, doors, layer_name, out) {
    var cands = [];
    for (var gy = r.y; gy <= r.y + r.h - s; gy++) {
        for (var gx = r.x; gx <= r.x + r.w - s; gx++) {
            if (bsp_loot_fits(r, gx, gy, s, doors)) array_push(cands, { x: gx, y: gy });
        }
    }

    var placed = 0;
    while (placed < count && array_length(cands) > 0) {
        var pick = irandom(array_length(cands) - 1);
        var c = cands[pick];
        array_delete(cands, pick, 1);

        if (!bsp_loot_area_free(occ, c.x, c.y, s)) continue;

        bsp_loot_mark(occ, c.x, c.y, s);
        array_push(out, instance_create_layer(c.x * BSP_TILE, c.y * BSP_TILE, layer_name, obj));
        placed++;
    }
}

// The loot piece closest to the player, if it is within BSP_LOOT_SELECT_DIST px.
// Returns noone when no loot is in range. Used by the loot Draw event so that
// only one selection box shows at a time.
function bsp_loot_closest() {
    var _best = noone;
    var _best_d = BSP_LOOT_SELECT_DIST;
    with (Loot_Parent) {
        var _d = distance_to_object(Player_1);
        if (_d <= _best_d) {
            _best_d = _d;
            _best = id;
        }
    }
    return _best;
}

// Spawns loot in every room of a generated floor. Returns the instances.
function bsp_spawn_loot(data) {
    var out = [];
    var occ = ds_grid_create(BSP_MAP_W, BSP_MAP_H);
    ds_grid_clear(occ, false);

    for (var i = 0; i < array_length(data.rooms); i++) {
        var r = data.rooms[i];
        // Big pieces go first, since they need more free space
        bsp_loot_fill_room(r, BSP_LOOT_1_SIZE, irandom_range(BSP_LOOT_1_MIN, BSP_LOOT_1_MAX),
            BSP_OBJ_LOOT_1, occ, data.doors, BSP_LAYER, out);
        bsp_loot_fill_room(r, BSP_LOOT_0_SIZE, irandom_range(BSP_LOOT_0_MIN, BSP_LOOT_0_MAX),
            BSP_OBJ_LOOT_0, occ, data.doors, BSP_LAYER, out);
    }

    ds_grid_destroy(occ);
    return out;
}

// Each room has a X% chance of a light near its middle (a quarter of the room
// either way). Returns the lights as light_make structs.
function bsp_roll_room_lights(rooms) {
    var _chance = random_range(0.5, 0.8);
    var _out = [];
    for (var i = 0; i < array_length(rooms); i++) {
        if (random(1) >= _chance) continue;

        var _r = rooms[i];
        var _cx = (_r.x + _r.w * 0.5) * BSP_TILE + random_range(-0.25, 0.25) * _r.w * BSP_TILE;
        var _cy = (_r.y + _r.h * 0.5) * BSP_TILE + random_range(-0.25, 0.25) * _r.h * BSP_TILE;
        var _radius = random_range(100, 200);
        var _intensity = random_range(0.25, 0.6);

        // 25% of room lights are red, the rest are warm white
        var _is_red = random(1) < 0.10;
        var _g_col = _is_red ? 0.1 : 0.95;
        var _b_col = _is_red ? 0.1 : 0.85;

        array_push(_out, light_make(_cx, _cy, _radius, _radius * 0.4,
            1.0, _g_col, _b_col, _intensity, 0, 360, true));
    }
    return _out;
}

// New room light layout for the current floor (called at the start of every wave)
function bsp_reroll_room_lights(_floor) {
	sfx_play(snd_breaker);
    _floor.room_lights = bsp_roll_room_lights(_floor.data.rooms);
}

// Generates a floor and spawns all its objects.
// Returns { data, instances } or undefined. Pass it to bsp_unload_floor later.
function bsp_load_floor(seed) {
    var data = bsp_generate_floor(seed);
    if (data == undefined) return undefined;

    var instances = [];
    bsp_append_list(instances, bsp_spawn_rects(data.grid, BSP_WALL, BSP_OBJ_WALL, BSP_LAYER, BSP_OBJ_WALL_H));
    bsp_append_list(instances, bsp_spawn_cells(data.grid, BSP_FLOOR, BSP_OBJ_FLOOR, BSP_LAYER));
    bsp_append_list(instances, bsp_spawn_cells(data.grid, BSP_CORRIDOR, BSP_OBJ_CORRIDOR, BSP_LAYER));
    bsp_append_list(instances, bsp_spawn_rects(data.grid, BSP_DOOR,     BSP_OBJ_DOOR,     BSP_LAYER, undefined));
    bsp_append_list(instances, bsp_spawn_loot(data));

    var room_lights = bsp_roll_room_lights(data.rooms);

    return { data: data, instances: instances, room_lights: room_lights };
}

function bsp_unload_floor(loaded) {
    if (loaded == undefined) return;
    for (var i = 0; i < array_length(loaded.instances); i++) {
        var inst = loaded.instances[i];
        if (instance_exists(inst)) instance_destroy(inst);
    }
    ds_grid_destroy(loaded.data.grid);
}

// =====================================================================
// Debug: print the floor to the output log
// # wall, . floor, = hallway, + door
// =====================================================================
function bsp_debug_print(data) {
    var glyphs = [" ", "#", ".", "=", "+"];
    show_debug_message("---- BSP seed " + string(data.seed)
        + " rooms=" + string(array_length(data.rooms))
        + " doors=" + string(array_length(data.doors)) + " ----");

    for (var py = 0; py < BSP_MAP_H; py++) {
        var line = "";
        for (var px = 0; px < BSP_MAP_W; px++) {
            line += glyphs[data.grid[# px, py]];
        }
        show_debug_message(line);
    }
}

// =====================================================================
// Hallway openings
// Punches through the wall at one end of a hallway across its full width.
// Stops at the first non-wall tile, so it always reaches walkable space
// (another hallway, a room, or a door). Never breaks through the outer
// boundary of the map.
// wall_pos: first wall line at the hallway end
// dir: -1 or +1, the direction going outward from the hallway
// =====================================================================
function bsp_open_end(grid, start, len, wall_pos, vertical, dir) {
    var limit = vertical ? BSP_MAP_H : BSP_MAP_W;

    for (var i = 0; i < len; i++) {
        var a = start + i;
        for (var step = 0; step < BSP_OPEN_DEPTH; step++) {
            var p = wall_pos + dir * step;
            if (p < 1 || p > limit - 2) break;      // stay inside the outer wall

            var gx = vertical ? a : p;
            var gy = vertical ? p : a;
            if (grid[# gx, gy] != BSP_WALL) break;  // reached walkable space
            grid[# gx, gy] = BSP_CORRIDOR;
        }
    }
}

// Opens both ends of every hallway
function bsp_open_hallway_ends(hallways, grid) {
    for (var i = 0; i < array_length(hallways); i++) {
        var h = hallways[i];
        if (h.vertical) {
            bsp_open_end(grid, h.x, h.w, h.y - 1,       true, -1);   // top end
            bsp_open_end(grid, h.x, h.w, h.y + h.h,     true,  1);   // bottom end
        } else {
            bsp_open_end(grid, h.y, h.h, h.x - 1,       false, -1);  // left end
            bsp_open_end(grid, h.y, h.h, h.x + h.w,     false,  1);  // right end
        }
    }
}