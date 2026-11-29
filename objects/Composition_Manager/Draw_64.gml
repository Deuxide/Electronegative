// =====================================================================
// Draw GUI event of Composition_Manager (v4).
// The molecule is scaled down, drawn in the top-left corner, and enclosed in a
// transparent black box sized to fit it. composition_layout() is still required.
// =====================================================================

// Per-element random colours, keyed by symbol
if (!variable_instance_exists(id, "atom_colors")) {
    atom_colors = {};
}

// Empty composition: show a placeholder and stop
if (array_length(composition.nodes) == 0) {
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_color(c_white);
    draw_text(20, 20, "(empty composition)");
    exit;
}

// ---- Settings ----
var _s = 0.5;        // scale of the molecule (0.5 = half size)
var _half = 22 * _s;  // half the side length of an atom square
var _line_w = 8;      // bond line width
var _pad = 16;        // padding inside the box
var _bx = 16;         // box top-left corner
var _by = 16;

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

// Size of the box: molecule extent (scaled) plus atom half-size on each side plus padding
var _box_w = (_max_x - _min_x) * _s + _half * 2 + _pad * 2;
var _box_h = (_max_y - _min_y) * _s + _half * 2 + _pad * 2;

// Offset that maps unscaled layout positions to screen positions
var _ox = _bx + _pad + _half - _min_x * _s;
var _oy = _by + _pad + _half - _min_y * _s;

// ---- Transparent black box ----
draw_set_alpha(0.5);
draw_set_color(c_black);
draw_rectangle(_bx, _by, _bx + _box_w, _by + _box_h, false);
draw_set_alpha(1);

// ---- Bonds (white, drawn before atoms so atoms cover the ends) ----
draw_set_color(c_white);

for (var i = 0; i < array_length(composition.bonds); i++) {
    var _bond = composition.bonds[i];
    var _ka = string(_bond.a);
    var _kb = string(_bond.b);

    if (!variable_struct_exists(_pos, _ka) || !variable_struct_exists(_pos, _kb)) continue;

    var _pa = variable_struct_get(_pos, _ka);
    var _pb = variable_struct_get(_pos, _kb);

    var _ax = _pa.x * _s + _ox;
    var _ay = _pa.y * _s + _oy;
    var _bxp = _pb.x * _s + _ox;
    var _byp = _pb.y * _s + _oy;

    // Unit normal to the bond, used to offset multiple lines
    var _dx = _bxp - _ax;
    var _dy = _byp - _ay;
    var _len = max(point_distance(0, 0, _dx, _dy), 0.001);
    var _nx = -_dy / _len;
    var _ny = _dx / _len;

    // Order 1 = one line, order 2 = two, order 3 = three
    for (var o = 0; o < _bond.order; o++) {
        var _off = (o - (_bond.order - 1) / 2) * 6 * _s;

        draw_line_width(
            _ax + _nx * _off, _ay + _ny * _off,
            _bxp + _nx * _off, _byp + _ny * _off,
            _line_w
        );
    }
}

// ---- Atoms (filled squares, one colour per element symbol, no outline, no text) ----
for (var i = 0; i < array_length(composition.nodes); i++) {
    var _node = composition.nodes[i];
    var _key = string(_node.id);

    if (!variable_struct_exists(_pos, _key)) continue;

    var _sym = _node.symbol;

    if (!variable_struct_exists(atom_colors, _sym)) {
        variable_struct_set(atom_colors, _sym, make_colour_rgb(
            irandom_range(60, 255),
            irandom_range(60, 255),
            irandom_range(60, 255)
        ));
    }

    var _p = variable_struct_get(_pos, _key);
    var _x = _p.x * _s + _ox;
    var _y = _p.y * _s + _oy;

    draw_set_color(variable_struct_get(atom_colors, _sym));
    draw_rectangle(_x - _half, _y - _half, _x + _half, _y + _half, false);
}

// ---- Formula label, just below the box ----
draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_color(c_white);
draw_text(_bx, _by + _box_h + 6, "Formula: " + composition_formula(composition));