// =====================================================================
// Round.gml : round helpers. The state lives in Round_Manager.
// Flow: cards -> player spawns (first time only) -> WAVE N -> enemies in chunks
//       -> wave cleared -> cards -> WAVE N+1 -> ...
// Timings are in frames (60 per second).
// =====================================================================

#macro ROUND_CARD_COUNT      3
#macro ROUND_CARD_W          170
#macro ROUND_CARD_H          230
#macro ROUND_CARD_GAP        28
#macro ROUND_CARD_PAD        12
#macro ROUND_WAVE_BASE       20     // enemies in wave 1
#macro ROUND_WAVE_STEP       10     // extra enemies per wave
#macro ROUND_CHUNK_SIZE      5      // enemies that arrive at once
#macro ROUND_CHUNK_MIN_T     600    // frames between chunks (10 s)
#macro ROUND_CHUNK_MAX_T     1200   // frames between chunks (20 s)
#macro ROUND_INTRO_T         120    // frames the WAVE text stays up (2 s)
#macro ROUND_INTRO_FADE_T    30     // the WAVE text fades out over its last frames
#macro ROUND_FAIL_T          90     // frames the "no bond" note stays up
#macro ROUND_SPAWN_MIN_DIST  300    // px: enemies spawn further than this from every player

// Enemies in a wave: 20 in wave 1, +10 every wave after.
function round_wave_size(_wave) {
    return ROUND_WAVE_BASE + ROUND_WAVE_STEP * (_wave - 1);
}

// Three different random gaseous elements for the card screen.
function round_roll_cards() {
    var _cards = [];
    var _tries = 0;

    while (array_length(_cards) < ROUND_CARD_COUNT && _tries < 200) {
        _tries++;
        var _el = get_random_element(global.gaseous_elements);
        if (is_undefined(_el)) break;

        var _dup = false;
        for (var i = 0; i < array_length(_cards); i++) {
            if (_cards[i][0] == _el[0]) _dup = true;
        }
        if (!_dup) array_push(_cards, _el);
    }
    return _cards;
}

// Trait lines for a card: a sign and the name, no values.
// One sign for 10 points or less, two signs for more than 10.
function round_trait_lines(_el) {
    var _lines = [];
    var _traits = _el[5];

    for (var i = 0; i < array_length(_traits); i++) {
        var _val = _traits[i][1];
        if (_val == 0) continue;

        var _mark = (_val > 0) ? "+" : "-";
        var _count = (abs(_val) > 10) ? 2 : 1;

        var _str = "";
        repeat (_count) _str += _mark;

        array_push(_lines, _str + _traits[i][0]);
    }
    return _lines;
}

// Card layout in GUI px: three cards centred on screen.
function round_card_x(_i) {
    var _total = ROUND_CARD_COUNT * ROUND_CARD_W + (ROUND_CARD_COUNT - 1) * ROUND_CARD_GAP;
    return (display_get_gui_width() - _total) / 2 + _i * (ROUND_CARD_W + ROUND_CARD_GAP);
}

function round_card_y() {
    return (display_get_gui_height() - ROUND_CARD_H) / 2;
}

// Index of the card under (_gx, _gy), or -1 if none.
function round_card_at(_gx, _gy, _n) {
    var _cy = round_card_y();
    for (var i = 0; i < _n; i++) {
        var _cx = round_card_x(i);
        if (point_in_rectangle(_gx, _gy, _cx, _cy, _cx + ROUND_CARD_W, _cy + ROUND_CARD_H)) return i;
    }
    return -1;
}

// Blank card: black panel, symbol, name, trait lines. _hot adds a white outline.
function round_draw_card(_x, _y, _el, _hot) {
    hud_panel(_x, _y, ROUND_CARD_W, ROUND_CARD_H);

    if (_hot) {
        draw_set_color(c_white);
        draw_rectangle(_x - 1, _y - 1, _x + ROUND_CARD_W, _y + ROUND_CARD_H, true);
    }

    draw_set_color(c_white);
    draw_set_halign(fa_center);
    draw_set_valign(fa_top);

    var _cx = _x + ROUND_CARD_W / 2;
    draw_text_transformed(_cx, _y + ROUND_CARD_PAD, _el[0], 3, 3, 0);
    draw_text(_cx, _y + 84, _el[1]);

    draw_set_halign(fa_left);
    var _lines = round_trait_lines(_el);
    for (var i = 0; i < array_length(_lines); i++) {
        draw_text(_x + ROUND_CARD_PAD, _y + 116 + i * 16, _lines[i]);
    }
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

// True if no player is closer than ROUND_SPAWN_MIN_DIST to (_x, _y).
function round_far_from_players(_x, _y) {
    var _p = instance_nearest(_x, _y, Player_Parent);
    if (!instance_exists(_p)) return true;
    return point_distance(_p.x, _p.y, _x, _y) > ROUND_SPAWN_MIN_DIST;
}

// Spawns up to _count of _obj on random floor tiles, all far from the players.
// Returns how many were placed.
function round_spawn_chunk(_obj, _count) {
    var _made = 0;
    var _tries = 0;

    while (_made < _count && _tries < _count * 400) {
        _tries++;
        var _px = enemy_tile_center(irandom(BSP_MAP_W - 1));
        var _py = enemy_tile_center(irandom(BSP_MAP_H - 1));

        if (!enemy_box_open(_px, _py, object_get_sprite(_obj))) continue;
        if (!round_far_from_players(_px, _py)) continue;

        instance_create_layer(_px, _py, BSP_LAYER, _obj);
        _made++;
    }
    return _made;
}

// Creates the player and its sprayer at the start point, and points the camera at the player.
function round_spawn_player() {
    var _p = instance_create_layer(ENEMY_START_X, ENEMY_START_Y, BSP_LAYER, Player_1);
    instance_create_layer(ENEMY_START_X, ENEMY_START_Y, BSP_LAYER, Chem_Sprayer);

    var _cam = instance_find(Camera_Manager, 0);
    if (instance_exists(_cam)) _cam.target = _p;

    return _p;
}
