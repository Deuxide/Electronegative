// =====================================================================
// Round.gml : round helpers. The state lives in Round_Manager.
// Flow: cards -> player spawns (first time only) -> WAVE N -> enemies in chunks
//       -> wave cleared -> cards -> WAVE N+1 -> ...
// Every 3 waves: enemy HP x1.5 from the next wave, and an upgrade screen (3 cards) comes before the element screen.
// Every 6 waves: the room grows and a new floor is generated.
// Timings are in frames (60 per second).
// =====================================================================

#macro ROUND_CARD_W          170
#macro ROUND_CARD_H          230
#macro ROUND_CARD_GAP        28
#macro ROUND_CARD_PAD        12
#macro ROUND_BADGE_Y         12     // symbol badge: top edge, from the card top
#macro ROUND_BADGE_SIZE      56     // symbol badge: square size
#macro ROUND_NAME_Y          76     // element name, or upgrade title
#macro ROUND_DIVIDER_Y       98     // thin line under the name
#macro ROUND_TRAITS_Y        108    // first trait line, or the upgrade value
#macro ROUND_DAMAGE_Y        (ROUND_CARD_H - 26)   // damage line at the bottom of an element card
#macro ROUND_COL_POS         make_colour_rgb(120, 230, 120)   // green: + traits and upgrade gains
#macro ROUND_COL_NEG         make_colour_rgb(240, 95, 95)     // red: - traits
#macro ROUND_COL_EDGE        make_colour_rgb(70, 70, 70)      // dividers
#macro ROUND_COL_MUTED       make_colour_rgb(170, 170, 170)   // small secondary text
#macro ROUND_WAVE_BASE       15     // enemies in wave 1
#macro ROUND_WAVE_STEP       10     // extra enemies per wave
#macro ROUND_CHUNK_SIZE      1      // enemies that arrive at once
#macro ROUND_CHUNK_MIN_T     60     // frames between chunks, low end of the range in wave 1 (1 s)
#macro ROUND_CHUNK_MAX_T     300    // frames between chunks, high end of the range in wave 1 (5 s)
#macro ROUND_CHUNK_SHRINK_T  48     // frames taken off both ends of the range each wave after wave 1 (0.8 s)
#macro ROUND_CHUNK_FLOOR_T   30     // chunks are never closer together than this (0.5 s)
#macro ROUND_INTRO_T         120    // frames the WAVE text stays up (2 s)
#macro ROUND_INTRO_FADE_T    30     // the WAVE text fades out over its last frames
#macro ROUND_FAIL_T          90     // frames the "no bond" note stays up
#macro ROUND_SPAWN_MIN_DIST  300    // px: enemies spawn further than this from every player

#macro ROUND_ENEMY_BASE_HP   10     // enemy HP in waves 1 to 3
#macro ROUND_HP_EVERY        3      // waves per enemy HP step
#macro ROUND_HP_MULT         1.5    // enemy HP multiplier per step (compounds)

#macro ROUND_UPGRADE_EVERY   3      // after these waves, an upgrade screen (3 cards) comes before the element screen
#macro ROUND_UPGRADE_AMMO    20     // max ammo added (current ammo rises by the same)
#macro ROUND_UPGRADE_HP      2      // max HP added (current HP rises by the same)
#macro ROUND_UPGRADE_STA     2      // max stamina added (current stamina rises by the same)

#macro ROUND_GROW_EVERY      6      // after these waves, the room grows and the floor is rebuilt
#macro ROUND_GROW_MULT       1.5    // room width and height multiplier, rounded down to a multiple of 8

// Points per sign: 1-5 is +, 6-10 is ++, 11-15 is +++, 16-20 is ++++
#macro ROUND_TRAIT_STEP       5
#macro ROUND_TRAIT_MAX_SIGNS  4


// Enemies in a wave: 20 in wave 1, +10 every wave after.
function round_wave_size(_wave) {
    return ROUND_WAVE_BASE + ROUND_WAVE_STEP * (_wave - 1);
}

// Frames until the next chunk in a wave. Wave 1 uses the range as set. Each wave after that
// takes ROUND_CHUNK_SHRINK_T off both ends, and neither end goes below ROUND_CHUNK_FLOOR_T.
function round_chunk_time(_wave) {
    var _cut = (_wave - 1) * ROUND_CHUNK_SHRINK_T;
    var _lo = max(ROUND_CHUNK_FLOOR_T, ROUND_CHUNK_MIN_T - _cut);
    var _hi = max(ROUND_CHUNK_FLOOR_T, ROUND_CHUNK_MAX_T - _cut);
    return irandom_range(_lo, _hi);
}

// Enemy HP for a wave: x1.5 every 3 waves.
// Waves 1-3: 10, waves 4-6: 15, waves 7-9: 22.5, waves 10-12: 33.75 ...
function round_enemy_hp(_wave) {
    var _steps = floor((_wave - 1) / ROUND_HP_EVERY);
    return ROUND_ENEMY_BASE_HP * power(ROUND_HP_MULT, _steps);
}

// _n different random gaseous elements.
function round_roll_elements(_n) {
    var _els = [];
    var _tries = 0;

    while (array_length(_els) < _n && _tries < 200) {
        _tries++;
        var _el = get_random_element(global.gaseous_elements);
        if (is_undefined(_el)) break;

        var _dup = false;
        for (var i = 0; i < array_length(_els); i++) {
            if (_els[i][0] == _el[0]) _dup = true;
        }
        if (!_dup) array_push(_els, _el);
    }
    return _els;
}

// Each card is a struct: { type: "element", el: [...] } or { type: "upgrade", key: "ammo" | "health" | "stamina" }.

// Upgrade screen: all three upgrades, one card each.
function round_build_upgrade_cards() {
    var _cards = [];
    var _keys = ["ammo", "health", "stamina"];
    for (var i = 0; i < array_length(_keys); i++) {
        array_push(_cards, { type: "upgrade", key: _keys[i] });
    }
    return _cards;
}

// Element screen: 3 random gaseous elements, one card each.
function round_build_element_cards() {
    var _cards = [];
    var _els = round_roll_elements(3);
    for (var i = 0; i < array_length(_els); i++) {
        array_push(_cards, { type: "element", el: _els[i] });
    }
    return _cards;
}

// The very first card screen: only Hydrogen, Oxygen and Fluorine.
function round_build_start_cards() {
    var _cards = [];
    var _symbols = ["H", "O", "F"];
    for (var i = 0; i < array_length(_symbols); i++) {
        var _el = round_find_element(_symbols[i]);
        if (!is_undefined(_el)) array_push(_cards, { type: "element", el: _el });
    }
    return _cards;
}

// Finds a gaseous element by its symbol. Returns undefined if it is not in the list.
function round_find_element(_symbol) {
    for (var i = 0; i < array_length(global.gaseous_elements); i++) {
        if (global.gaseous_elements[i][0] == _symbol) return global.gaseous_elements[i];
    }
    return undefined;
}

// Net damage change of one element: the sum of its damage traits.
// Flammable, Corrosive, Acidic and Toxic all add to the damage stream (see spray_effects_from_traits).
function round_damage_delta(_el) {
    var _sum = 0;
    var _traits = _el[5];
    for (var i = 0; i < array_length(_traits); i++) {
        var _name = _traits[i][0];
        if (_name == "Flammable" || _name == "Corrosive" || _name == "Acidic" || _name == "Toxic") {
            _sum += _traits[i][1];
        }
    }
    return _sum;
}

// Trait lines for a card: a sign and the name, no values.
// Signs follow the points: + for 1-5, ++ for 6-10, +++ for 11-15, ++++ for 16-20.
// Positive traits come first. Each line is { str: "++Name", pos: true }.
function round_trait_lines(_el) {
    var _pos = [];
    var _neg = [];
    var _traits = _el[5];

    for (var i = 0; i < array_length(_traits); i++) {
        var _val = _traits[i][1];
        if (_val == 0) continue;

        var _is_pos = (_val > 0);
        var _mark = _is_pos ? "+" : "-";
        var _count = clamp(ceil(abs(_val) / ROUND_TRAIT_STEP), 1, ROUND_TRAIT_MAX_SIGNS);

        var _str = "";
        repeat (_count) _str += _mark;

        var _line = { str: _str + _traits[i][0], pos: _is_pos };
        if (_is_pos) array_push(_pos, _line);
        else array_push(_neg, _line);
    }

    var _lines = [];
    for (var _p = 0; _p < array_length(_pos); _p++) array_push(_lines, _pos[_p]);
    for (var _q = 0; _q < array_length(_neg); _q++) array_push(_lines, _neg[_q]);
    return _lines;
}

// Card layout in GUI px: _n cards in one row, centred on screen.
function round_card_x(_i, _n) {
    var _total = _n * ROUND_CARD_W + (_n - 1) * ROUND_CARD_GAP;
    return (display_get_gui_width() - _total) / 2 + _i * (ROUND_CARD_W + ROUND_CARD_GAP);
}

function round_card_y() {
    return (display_get_gui_height() - ROUND_CARD_H) / 2;
}

// Index of the card under (_gx, _gy), or -1 if none.
function round_card_at(_gx, _gy, _n) {
    var _cy = round_card_y();
    for (var i = 0; i < _n; i++) {
        var _cx = round_card_x(i, _n);
        if (point_in_rectangle(_gx, _gy, _cx, _cy, _cx + ROUND_CARD_W, _cy + ROUND_CARD_H)) return i;
    }
    return -1;
}

// Black panel for any card. _hot adds a white outline.
function round_card_frame(_x, _y, _hot) {
    hud_panel(_x, _y, ROUND_CARD_W, ROUND_CARD_H);

    if (_hot) {
        draw_set_alpha(1);
        draw_set_color(c_white);
        draw_rectangle(_x - 1, _y - 1, _x + ROUND_CARD_W, _y + ROUND_CARD_H, true);
    }
}

// Thin divider across the card, under the name or title.
function round_draw_divider(_x, _y) {
    draw_set_alpha(1);
    draw_set_color(ROUND_COL_EDGE);
    draw_line(_x + ROUND_CARD_PAD, _y, _x + ROUND_CARD_W - ROUND_CARD_PAD, _y);
}

// Square outline at the top of the card, centred. Holds the symbol or the upgrade sign.
function round_draw_badge(_x, _y, _col) {
	var _prev_font = draw_get_font();
    draw_set_font(HUD_FONT);
	
	
    var _bx = _x + (ROUND_CARD_W - ROUND_BADGE_SIZE) / 2;
    var _by = _y + ROUND_BADGE_Y;
    draw_set_alpha(1);
    draw_set_color(_col);
    draw_rectangle(_bx, _by, _bx + ROUND_BADGE_SIZE, _by + ROUND_BADGE_SIZE, true);
	
	draw_set_font(_prev_font)
}

// Element card: symbol in a badge outlined in the element's CPK colour, name, divider,
// then the trait lines: green for +, red for -.
// Element card: symbol in a badge outlined in the element's CPK colour, name, divider,
// then the trait lines: green for +, red for -.
function round_draw_element_card(_x, _y, _el, _hot) {
    var _prev_font = draw_get_font();
    draw_set_font(HUD_FONT);

    round_card_frame(_x, _y, _hot);

    var _cx = _x + ROUND_CARD_W / 2;

    round_draw_badge(_x, _y, _el[6]);
    draw_set_color(c_white);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    draw_text_transformed(_cx, _y + ROUND_BADGE_Y + ROUND_BADGE_SIZE / 2, string_upper(_el[0]), 3, 3, 0);

    draw_set_valign(fa_top);
    draw_text(_cx, _y + ROUND_NAME_Y, string_upper(_el[1]));
    round_draw_divider(_x, _y + ROUND_DIVIDER_Y);

    draw_set_halign(fa_left);
    var _lines = round_trait_lines(_el);
    var _n = array_length(_lines);
    // Normal line spacing, packed tighter only if there are many traits
    var _gap = (_n > 0) ? min(16, (ROUND_DAMAGE_Y - 6 - ROUND_TRAITS_Y) / _n) : 16;
    for (var i = 0; i < _n; i++) {
        draw_set_color(_lines[i].pos ? ROUND_COL_POS : ROUND_COL_NEG);
        draw_text(_x + ROUND_CARD_PAD, _y + ROUND_TRAITS_Y + i * _gap, string_upper(_lines[i].str));
    }

    // Damage direction: one sign only. + raises damage, - lowers it.
    var _dd = round_damage_delta(_el);
    if (_dd != 0) {
        draw_set_halign(fa_center);
        draw_set_color(_dd > 0 ? ROUND_COL_POS : ROUND_COL_NEG);
        draw_text(_cx, _y + ROUND_DAMAGE_Y, (_dd > 0 ? "+" : "-") + "DAMAGE");
    }

    draw_set_halign(fa_left);
    draw_set_color(c_white);
    draw_set_font(_prev_font);
}

function round_upgrade_title(_key) {
    switch (_key) {
        case "ammo":    return "AMMO";
        case "health":  return "HEALTH";
        case "stamina": return "STAMINA";
    }
    return "";
}

// The gain, as a big number: "+20", "+2", ...
function round_upgrade_value(_key) {
    switch (_key) {
        case "ammo":    return "+" + string(ROUND_UPGRADE_AMMO);
        case "health":  return "+" + string(ROUND_UPGRADE_HP);
        case "stamina": return "+" + string(ROUND_UPGRADE_STA);
    }
    return "";
}

// What the gain is, under the number.
function round_upgrade_label(_key) {
    switch (_key) {
        case "ammo":    return "max ammo";
        case "health":  return "max HP";
        case "stamina": return "max stamina";
    }
    return "";
}

// Upgrade card: green + badge, title, the gain in green, UPGRADE tag at the bottom.
// Upgrade card: green + badge, title, the gain in green, UPGRADE tag at the bottom.
function round_draw_upgrade_card(_x, _y, _key, _hot) {
    var _prev_font = draw_get_font();
    draw_set_font(HUD_FONT);

    round_card_frame(_x, _y, _hot);

    var _cx = _x + ROUND_CARD_W / 2;

    round_draw_badge(_x, _y, ROUND_COL_POS);
    draw_set_color(ROUND_COL_POS);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    draw_text_transformed(_cx, _y + ROUND_BADGE_Y + ROUND_BADGE_SIZE / 2, "+", 3, 3, 0);

    draw_set_valign(fa_top);
    draw_set_color(c_white);
    draw_text(_cx, _y + ROUND_NAME_Y, string_upper(round_upgrade_title(_key)));
    round_draw_divider(_x, _y + ROUND_DIVIDER_Y);

    draw_set_color(ROUND_COL_POS);
    draw_text_transformed(_cx, _y + ROUND_TRAITS_Y, round_upgrade_value(_key), 2.5, 2.5, 0);

    draw_set_color(c_white);
    draw_text(_cx, _y + ROUND_TRAITS_Y + 44, string_upper(round_upgrade_label(_key)));

    draw_set_color(ROUND_COL_MUTED);
    draw_text(_cx, _y + ROUND_CARD_H - 24, "UPGRADE");
    draw_set_color(c_white);
    draw_set_font(_prev_font);
}

// Adds the element to the composition. Returns false if it didn't bond
// (the hub replacement roll can fail), so the cards stay up for another pick.
function round_bond_card(_symbol) {
    var _cm = instance_find(Composition_Manager, 0);
    if (!instance_exists(_cm)) return false;

    var _ok = composition_add(_cm.composition, _symbol, "gas");
    if (_ok) _cm.profile_dirty = true;
    return _ok;
}

// Applies an upgrade to the player or their weapon.
// Returns false if there is nothing to upgrade yet.
function round_apply_upgrade(_key) {
    var _p = instance_find(Player_Parent, 0);
    var _w = instance_find(Weapon_Parent, 0);

    switch (_key) {
        case "ammo":
            if (!instance_exists(_w)) return false;
            _w.max_ammo += ROUND_UPGRADE_AMMO;
            _w.ammo += ROUND_UPGRADE_AMMO;
            return true;

        case "health":
            if (!instance_exists(_p)) return false;
            _p.hp_max += ROUND_UPGRADE_HP;
            _p.hp += ROUND_UPGRADE_HP;
            return true;

        case "stamina":
            if (!instance_exists(_p)) return false;
            _p.stamina_max += ROUND_UPGRADE_STA;
            _p.stamina += ROUND_UPGRADE_STA;
            return true;
    }
    return false;
}

// Room size after one growth step: x ROUND_GROW_MULT, rounded down to a multiple of BSP_TILE.
function round_grown_size(_v) {
    return floor(_v * ROUND_GROW_MULT / BSP_TILE) * BSP_TILE;
}

// Grows the room in place. BSP_MAP_W and BSP_MAP_H read room_width and room_height, so they follow.
function round_grow_room() {
    room_set_width(room, round_grown_size(room_width));
    room_set_height(room, round_grown_size(room_height));
}

// Unloads the current floor and generates a new one at the current room size.
// Retries a few seeds in case a seed fails to connect.
function round_rebuild_floor() {
    if (!instance_exists(obj_bsp_controller)) return;
    var _c = instance_find(obj_bsp_controller, 0);

    bsp_unload_floor(_c.current_floor);
    if (_c.nav_grid != undefined) mp_grid_destroy(_c.nav_grid);

    _c.current_floor = undefined;
    _c.nav_grid = undefined;

    for (var _try = 0; _try < 5 && _c.current_floor == undefined; _try++) {
        _c.run_seed = random_range(10000, 99999);
        _c.current_floor = bsp_load_floor(_c.run_seed);
    }

    if (_c.current_floor != undefined) {
        _c.nav_grid = path_build_mp_grid(_c.current_floor.data.grid);
    }
}

// Walkable tile nearest the middle of the floor, as a pixel position for the player.
function round_find_start() {
    var _spr = object_get_sprite(Player_1);
    var _cx = floor(BSP_MAP_W / 2);
    var _cy = floor(BSP_MAP_H / 2);
    var _max = max(BSP_MAP_W, BSP_MAP_H);

    // Search outward in square rings from the centre
    for (var _r = 0; _r < _max; _r++) {
        for (var _dy = -_r; _dy <= _r; _dy++) {
            for (var _dx = -_r; _dx <= _r; _dx++) {
                if (max(abs(_dx), abs(_dy)) != _r) continue;

                var _px = enemy_tile_center(_cx + _dx);
                var _py = enemy_tile_center(_cy + _dy);
                if (enemy_box_open(_px, _py, _spr)) return { x: _px, y: _py };
            }
        }
    }

    return { x: enemy_tile_center(_cx), y: enemy_tile_center(_cy) };
}

// Moves the player and sprayer to the start point, e.g. after the floor is rebuilt.
function round_move_player_to_start(_p) {
    var _s = round_find_start();
    var _sx = _s.x;
    var _sy = _s.y;

    _p.x = _sx;
    _p.y = _sy;
    _p.xprevious = _sx;
    _p.yprevious = _sy;

    with (Chem_Sprayer) {
        x = _sx;
        y = _sy;
    }
}

// True if no player is closer than ROUND_SPAWN_MIN_DIST to (_x, _y).
function round_far_from_players(_x, _y) {
    var _p = instance_nearest(_x, _y, Player_Parent);
    if (!instance_exists(_p)) return true;
    return point_distance(_p.x, _p.y, _x, _y) > ROUND_SPAWN_MIN_DIST;
}

// Spawns up to _count of _obj on random floor tiles, all far from the players.
// Each enemy gets _hp. Returns how many were placed.
function round_spawn_chunk(_obj, _count, _hp) {
    var _made = 0;
    var _tries = 0;

    while (_made < _count && _tries < _count * 400) {
        _tries++;
        var _px = enemy_tile_center(irandom(BSP_MAP_W - 1));
        var _py = enemy_tile_center(irandom(BSP_MAP_H - 1));

        if (!enemy_box_open(_px, _py, object_get_sprite(_obj))) continue;
        if (!round_far_from_players(_px, _py)) continue;

        var _inst = instance_create_layer(_px, _py, BSP_LAYER, _obj);
        _inst.hp = _hp;
        _inst.hp_flash_ref = _hp;
        _made++;
    }
    return _made;
}

// Creates the player and its sprayer at the start point, and points the camera at the player.
function round_spawn_player() {
    var _s = round_find_start();
    var _p = instance_create_layer(_s.x, _s.y, BSP_LAYER, Player_1);
    instance_create_layer(_s.x, _s.y, BSP_LAYER, Chem_Sprayer);

    var _cam = instance_find(Camera_Manager, 0);
    if (instance_exists(_cam)) _cam.target = _p;

    return _p;
}
