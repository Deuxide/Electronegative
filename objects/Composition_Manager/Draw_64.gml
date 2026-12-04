// =====================================================================
// Draw GUI event of Composition_Manager
// Based on your version. Your settings are kept as they are.
// Added: each atom's square = base size x element radius (index 7).
// Colours come from index 6 (CPK). Bonds are rigid straight lines.
// composition_layout() must still exist.
// =====================================================================

// ---- One-time setup ----
if (!variable_instance_exists(id, "atom_colors")) atom_colors = {};
if (!variable_instance_exists(id, "atom_radii")) atom_radii = {};
if (!variable_instance_exists(id, "temperature_k")) temperature_k = 300;   // Kelvin
if (!variable_instance_exists(id, "vibe_atoms")) vibe_atoms = {};
var _temp_now = is_undefined(spray_profile) ? temperature_k : spray_profile.temperature_k;

// Empty composition: show a placeholder and stop
if (array_length(composition.nodes) == 0) {
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_color(c_white);
    draw_text(20, 20, "(empty composition)");
    exit;
}

// ---- Settings ----
var _s = 0.5;                    // scale of the molecule
var _half = 18 * _s;             // base half-side of an atom square, before the radius multiplier

// Largest radius in the element table, so the box still fits big atoms
var _max_r = 1;

for (var e = 0; e < array_length(global.gaseous_elements); e++) {
    _max_r = max(_max_r, global.gaseous_elements[e][7]);
}

var _half_max = _half * _max_r;

var _line_w = 8;                 // bond line width
var _pad = 16;                   // padding inside the box
var _box_x = 4;                  // box top-left corner
var _box_y = 4;

var _amp = log10(_temp_now / 90 + 1);  // vibration offset in GUI px (slight change with temperature)
var _f = log10(_temp_now / 30 + 1);     // frequency multiplier (strong change with temperature)
var _dt = delta_time / 1000000;             // seconds since last frame

// Layout is in unscaled units, then scaled when drawing
var _pos = composition_layout(composition, 64);

// Bounding box of the molecule (unscaled)
var _min_x = infinity;
var _max_x = -infinity;
var _min_y = infinity;
var _max_y = -infinity;

for (var i = 0; i < array_length(composition.nodes); i++) {
    var _key = string(composition.nodes[i].id);

    if (!variable_struct_exists(_pos, _key)) continue;

    var _p = variable_struct_get(_pos, _key);

    _min_x = min(_min_x, _p.x);
    _max_x = max(_max_x, _p.x);
    _min_y = min(_min_y, _p.y);
    _max_y = max(_max_y, _p.y);
}

// Box size: molecule extent + largest atom + padding + room for vibration
var _box_w = (_max_x - _min_x) * _s + _half_max * 2 + _pad * 2 + _amp * 2;
var _box_h = (_max_y - _min_y) * _s + _half_max * 2 + _pad * 2 + _amp * 2;

// Offset that maps unscaled layout positions to screen positions
var _ox = _box_x + _pad + _half_max + _amp - _min_x * _s;
var _oy = _box_y + _pad + _half_max + _amp - _min_y * _s;

// ---- Atom screen positions, each atom vibrating on its own ----
var _scr = {};   // node id (string) -> { x, y } on screen

for (var i = 0; i < array_length(composition.nodes); i++) {
    var _node = composition.nodes[i];
    var _key = string(_node.id);

    if (!variable_struct_exists(_pos, _key)) continue;

    // Each atom gets its own phases, speed and phase accumulator, chosen once
    if (!variable_struct_exists(vibe_atoms, _key)) {
        variable_struct_set(vibe_atoms, _key, {
            phase_x: random(2 * pi),
            phase_y: random(2 * pi),
            speed: random_range(1.5, 3.5),
            acc: 0
        });
    }

    var _v = variable_struct_get(vibe_atoms, _key);

    // Advance the accumulator by a temperature-scaled speed, so frequency changes smoothly
    _v.acc += _dt * _v.speed * _f;
    var _w = _v.acc * 2 * pi;

    var _p = variable_struct_get(_pos, _key);
    var _x = _p.x * _s + _ox + sin(_w + _v.phase_x) * _amp;
    var _y = _p.y * _s + _oy + sin(_w * 1.3 + _v.phase_y) * _amp;

    variable_struct_set(_scr, _key, { x: _x, y: _y });
}

// ---- Transparent black box ----
draw_set_alpha(0.87);
draw_set_color(c_black);
draw_rectangle(_box_x, _box_y, _box_x + _box_w, _box_y + _box_h, false);
draw_set_alpha(1);

// ---- Bonds (white, rigid straight lines from atom centre to atom centre) ----
draw_set_color(c_white);

for (var i = 0; i < array_length(composition.bonds); i++) {
    var _bond = composition.bonds[i];
    var _ka = string(_bond.a);
    var _kb = string(_bond.b);

    if (!variable_struct_exists(_scr, _ka) || !variable_struct_exists(_scr, _kb)) continue;

    var _a = variable_struct_get(_scr, _ka);
    var _b = variable_struct_get(_scr, _kb);

    // Unit normal to the bond, used to offset multiple lines
    var _dx = _b.x - _a.x;
    var _dy = _b.y - _a.y;
    var _len = max(point_distance(0, 0, _dx, _dy), 0.001);
    var _nx = -_dy / _len;
    var _ny = _dx / _len;

    // Order 1 = one line, order 2 = two, order 3 = three (parallel, straight)
    for (var o = 0; o < _bond.order; o++) {
        var _off = (o - (_bond.order - 1) / 2) * 6 * _s;

        draw_line_width(
            _a.x + _nx * _off, _a.y + _ny * _off,
            _b.x + _nx * _off, _b.y + _ny * _off,
            _line_w
        );
    }
}

// ---- Atoms (filled squares, CPK colour and radius from the element database) ----
for (var i = 0; i < array_length(composition.nodes); i++) {
    var _node = composition.nodes[i];
    var _key = string(_node.id);

    if (!variable_struct_exists(_scr, _key)) continue;

    var _sym = _node.symbol;

    // Look up colour and radius the first time this symbol is drawn
    if (!variable_struct_exists(atom_colors, _sym)) {
        var _el = element_find(_sym, _node.state);
        var _col = is_undefined(_el) ? c_fuchsia : _el[6];
        var _rad = is_undefined(_el) ? 1 : _el[7];

        variable_struct_set(atom_colors, _sym, _col);
        variable_struct_set(atom_radii, _sym, _rad);
    }

    var _h = _half * variable_struct_get(atom_radii, _sym);
    var _p = variable_struct_get(_scr, _key);

    draw_set_color(variable_struct_get(atom_colors, _sym));
    draw_rectangle(_p.x - _h, _p.y - _h, _p.x + _h, _p.y + _h, false);
}

// ---- Formula and temperature label, just below the box ----
draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_color(c_white);
//draw_text(_box_x, _box_y + _box_h + 2, "   " + composition_formula(composition));
//draw_text(_box_x, _box_y + _box_h + 20, "   T = " + string(temperature_k) + " K");