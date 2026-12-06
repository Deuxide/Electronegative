// Main menu. Screens: "main" (PLAY, HELP, QUIT) and "help" (controls only).
screen = "main";
options = ["PLAY", "HELP", "QUIT"];
selected = 0;

btn_w   = 160;
btn_h   = 28;
btn_gap = 12;

// Rectangle of button _i: centred horizontally, stacked down from the middle of the screen.
button_rect = function(_i) {
    var _x1 = display_get_gui_width() / 2 - btn_w / 2;
    var _y1 = display_get_gui_height() / 2 + _i * (btn_h + btn_gap) - 10;
    return { x1: _x1, y1: _y1, x2: _x1 + btn_w, y2: _y1 + btn_h };
};

// Background molecules: random compositions of gaseous elements, drifting slowly behind the menu.
if (!variable_global_exists("gaseous_elements")) store();   // the game room sets this up; the menu may open first
mol_count     = 14;
mol_bond      = 32;   // px between bonded atoms: composition uses 64 units at its 0.5 scale
mol_line_w    = 8;    // bond thickness, same as the composition
mol_atom_half = 9;    // atom half-size = 18 x 0.5 x element radius, same as the composition

// One random molecule: 1 to 5 atoms, each bonded to an earlier atom. Atoms are kept in polar form
// (distance r and angle th from the molecule's centre), so the whole molecule can turn.
mol_make = function() {
    var _els = global.gaseous_elements;
    var _ox = [0];
    var _oy = [0];
    var _el = [_els[irandom(array_length(_els) - 1)]];
    var _bonds = [];
    var _n = irandom_range(1, 5);
    for (var i = 1; i < _n; i++) {
        var _p = irandom(i - 1);
        var _dir = random(360);
        array_push(_ox, _ox[_p] + lengthdir_x(mol_bond, _dir));
        array_push(_oy, _oy[_p] + lengthdir_y(mol_bond, _dir));
        array_push(_el, _els[irandom(array_length(_els) - 1)]);
        array_push(_bonds, { a: _p, b: i });
    }
    var _atoms = [];
    var _reach = 0;   // distance from the centre to the farthest square corner, used for edge wrapping
    for (var j = 0; j < _n; j++) {
        var _r = point_distance(0, 0, _ox[j], _oy[j]);
        _reach = max(_reach, _r + mol_atom_half * _el[j][7] * 1.42);
        array_push(_atoms, {
            r: _r,
            th: point_direction(0, 0, _ox[j], _oy[j]),
            el: _el[j]
        });
    }
    return {
        x: random(display_get_gui_width()),
        y: random(display_get_gui_height()),
        vx: random_range(-0.25, 0.25),
        vy: random_range(-0.25, 0.25),
        ang: random(360),
        spin: random_range(-0.3, 0.3),
        reach: _reach,
        atoms: _atoms,
        bonds: _bonds
    };
};

molecules = [];
for (var _k = 0; _k < mol_count; _k++) array_push(molecules, mol_make());

// Draws every molecule: bonds first, then atoms in their element colour. Faint, so the menu stays readable.
mol_draw_all = function() {
    for (var m = 0; m < array_length(molecules); m++) {
        var _mol = molecules[m];

        // Bonds: thick white lines, centre to centre (same as the composition)
        draw_set_alpha(1);
        draw_set_color(c_white);
        for (var b = 0; b < array_length(_mol.bonds); b++) {
            var _a = _mol.atoms[_mol.bonds[b].a];
            var _c = _mol.atoms[_mol.bonds[b].b];
            draw_line_width(
                _mol.x + lengthdir_x(_a.r, _a.th + _mol.ang), _mol.y + lengthdir_y(_a.r, _a.th + _mol.ang),
                _mol.x + lengthdir_x(_c.r, _c.th + _mol.ang), _mol.y + lengthdir_y(_c.r, _c.th + _mol.ang),
                mol_line_w);
        }

        // Atoms: filled squares in CPK colour, sized by element radius (same as the composition)
        for (var j = 0; j < array_length(_mol.atoms); j++) {
            var _at = _mol.atoms[j];
            var _px = _mol.x + lengthdir_x(_at.r, _at.th + _mol.ang);
            var _py = _mol.y + lengthdir_y(_at.r, _at.th + _mol.ang);
            var _h = mol_atom_half * _at.el[7];
            draw_set_color(_at.el[6]);
            draw_rectangle(_px - _h, _py - _h, _px + _h, _py + _h, false);
        }
    }
    draw_set_color(c_white);
};

// Moves every molecule and wraps it at the screen edges.
mol_update_all = function() {
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    for (var m = 0; m < array_length(molecules); m++) {
        var _mol = molecules[m];
        _mol.x += _mol.vx;
        _mol.y += _mol.vy;
        _mol.ang += _mol.spin;
        if (_mol.x < -_mol.reach) _mol.x = _gw + _mol.reach;
        else if (_mol.x > _gw + _mol.reach) _mol.x = -_mol.reach;
        if (_mol.y < -_mol.reach) _mol.y = _gh + _mol.reach;
        else if (_mol.y > _gh + _mol.reach) _mol.y = -_mol.reach;
    }
};

// Runs one menu option.
activate = function(_i) {
    switch (options[_i]) {
        case "PLAY": room_goto(Game); break;
        case "HELP": screen = "help"; break;
        case "QUIT": game_end(); break;
    }
};
