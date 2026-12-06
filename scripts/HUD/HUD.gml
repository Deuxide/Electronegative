// =====================================================================
// HUD.gml : minimal HUD, drawn from the GUI event of UIX_Manager.
// Top-right : player vitals (HP and stamina bars)
// Bottom-left: weapon panel (ammo bar, pressure, temperature, average damage)
// Every panel is a black square with padding, alpha 0.87.
// The HUD only reads state. It never changes the player, weapon or composition.
// =====================================================================

#macro HUD_ALPHA           0.87   // panel opacity
#macro HUD_MARGIN          16     // px from the GUI edges
#macro HUD_PAD             10     // padding inside each panel, px
#macro HUD_BAR_W           300    // bar length, px
#macro HUD_BAR_H           14     // bar thickness, px
#macro HUD_LINE_H          16     // height of one text row, px
#macro HUD_TEXT_GAP        5      // space between a text row and its bar, px
#macro HUD_GAP             8      // gap between rows and panels, px
#macro HUD_PANEL_W         (HUD_BAR_W + HUD_PAD * 2)

// One bar row: text, space, bar
#macro HUD_BAR_ROW_H       (HUD_LINE_H + HUD_TEXT_GAP + HUD_BAR_H)

#macro HUD_REF_TEMP_K      300    // temperature at which pressure equals its base value (K)
#macro HUD_PRESSURE_SCALE  1      // tuning knob for the pressure readout

// Bitmap font from the Font2 sprite (26 frames = A-Z, in order). Created on first use, then reused.
// Glyph order must match the frames in Font2 exactly (frame 0 = A, last frame = =)
#macro FONT_CHARS "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 /+-,.%():="

function get_hud_font() {
    if (!variable_global_exists("hud_font_ref")) {
        global.hud_font_ref = font_add_sprite_ext(Font2, FONT_CHARS, true, 2);
    }
    return global.hud_font_ref;
}
#macro HUD_FONT get_hud_font()


// Black square panel at HUD_ALPHA opacity.
function hud_panel(_x, _y, _w, _h) {
    draw_set_alpha(HUD_ALPHA);
    draw_set_color(c_black);
    draw_rectangle(_x, _y, _x + _w, _y + _h, false);
    draw_set_alpha(1);
}

// Bar filled to _value / _max, using draw_healthbar.
function hud_bar(_x, _y, _value, _max, _col, _col2 = _col) {
    var _pct = (_max > 0) ? clamp(_value / _max, 0, 1) * 100 : 0;
    draw_healthbar(_x, _y, _x + HUD_BAR_W, _y + HUD_BAR_H,
                   _pct, c_dkgray, _col, _col2, 0, true, false);
}

// One line of text at the top-left of (_x, _y).
function hud_text(_x, _y, _str, _col = c_white) {
	draw_text(_x, _y, string_upper(_str));
    draw_set_font(HUD_FONT);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_color(_col);
    draw_text(_x, _y, _str);
}

// Pressure readout. Placeholder formula until the game has real gas pressure:
// burst force (droplets x speed), scaled by temperature relative to HUD_REF_TEMP_K.
function hud_pressure(_profile, _temperature_k) {
    return _profile.droplets * _profile.speed
         * (_temperature_k / HUD_REF_TEMP_K) * HUD_PRESSURE_SCALE;
}

// Average damage per second of the damage-over-time effect in the profile.
// A droplet hit gives one second of it, so this is also damage per hit.
function hud_avg_damage(_profile) {
    for (var i = 0; i < array_length(_profile.effects); i++) {
        var _e = _profile.effects[i];
        if (status_is_dot(_e.id)) return _e.strength * 5;
    }
    return 0;
}

// White fill from the left over a bar, for reload progress (0 to 1).
function hud_reload_bar(_x, _y, _progress) {
    draw_set_alpha(1);
    draw_set_color(c_white);
    draw_rectangle(_x, _y, _x + HUD_BAR_W * clamp(_progress, 0, 1), _y + HUD_BAR_H, false);
}


#macro HUD_INV_SLOT_W  96
#macro HUD_INV_SLOT_H  64
#macro HUD_INV_GAP     6

// Inventory: the INV_SLOTS slots stacked vertically in the bottom-right corner,
// slot 1 on top. Each slot shows its key number. A filled slot also shows its
// item and count. A slot being held fills from the left, so the player can see
// the one-second hold.
function hud_inventory(_p) {
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _col_h = INV_SLOTS * HUD_INV_SLOT_H + (INV_SLOTS - 1) * HUD_INV_GAP;
    var _x0 = _gw - HUD_MARGIN - HUD_INV_SLOT_W;
    var _top = _gh - HUD_MARGIN - _col_h;

    for (var i = 0; i < INV_SLOTS; i++) {
        var _sx = _x0;
        var _y0 = _top + i * (HUD_INV_SLOT_H + HUD_INV_GAP);
        hud_panel(_sx, _y0, HUD_INV_SLOT_W, HUD_INV_SLOT_H);
        hud_text(_sx + 4, _y0 + 2, string(i + 1), c_silver);

        var _s = _p.inv_slots[i];
        if (_s != undefined) {
            var _spr = inv_item_sprite(_s.item);
            var _sc = 2;
            draw_sprite_ext(_spr, 0,
                _sx + 8 + sprite_get_xoffset(_spr) * _sc,
                _y0 + 17 + sprite_get_yoffset(_spr) * _sc,
                _sc, _sc, 0, c_white, 1);
            hud_text(_sx + 44, _y0 + 16, "x" + string(_s.count));
        }

        // Hold progress along the bottom edge
        if (_p.inv_hold[i] > 0 && !_p.inv_used[i]) {
            var _f = clamp(_p.inv_hold[i] / INV_HOLD_TIME, 0, 1);
            draw_set_alpha(1);
            draw_set_color(c_white);
            draw_rectangle(_sx, _y0 + HUD_INV_SLOT_H - 4, _sx + HUD_INV_SLOT_W * _f, _y0 + HUD_INV_SLOT_H, false);
        }
    }
}

// Draws the whole HUD. Call from the GUI event (Draw 64).
function hud_draw() {
	var _prev_font = draw_get_font();
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();

    var _hx_pad = HUD_PAD;

    // Panel heights
    var _vit_h = HUD_PAD * 2 + 2 * HUD_BAR_ROW_H + HUD_GAP;
    var _wpn_h = HUD_PAD * 2 + HUD_BAR_ROW_H + HUD_GAP + 3 * HUD_LINE_H;

    // Vitals: top-right corner
    var _vit_x = _gw - HUD_MARGIN - HUD_PANEL_W;
    var _vit_y = HUD_MARGIN;

    // Weapon: bottom-left corner
    var _wpn_x = HUD_MARGIN;
    var _wpn_y = _gh - HUD_MARGIN - _wpn_h;

    // ---------------- Vitals: HP and stamina ----------------
    var _player = instance_find(Player_Parent, 0);
    var _has_player = instance_exists(_player);

    var _hp     = _has_player ? _player.hp : 0;
    var _hp_max = _has_player ? _player.hp_max : 0;
    var _sta     = _has_player ? _player.stamina : 0;
    var _sta_max = _has_player ? _player.stamina_max : 0;

    hud_panel(_vit_x, _vit_y, HUD_PANEL_W, _vit_h);

    var _tx = _vit_x + _hx_pad;
    var _ry = _vit_y + HUD_PAD;

    hud_text(_tx, _ry, "HP " + string(floor(_hp)) + " / " + string(_hp_max));
    hud_bar(_tx, _ry + HUD_LINE_H + HUD_TEXT_GAP, _hp, _hp_max, c_red);

    _ry += HUD_BAR_ROW_H + HUD_GAP;

    hud_text(_tx, _ry, "STA " + string(floor(_sta)) + " / " + string(_sta_max));
    hud_bar(_tx, _ry + HUD_LINE_H + HUD_TEXT_GAP, _sta, _sta_max, c_lime);

    // ---------------- Weapon: ammo and spray stats ----------------
    var _weapon = instance_find(Weapon_Parent, 0);
    var _has_weapon = instance_exists(_weapon);
    var _cm = instance_find(Composition_Manager, 0);
    var _has_cm = instance_exists(_cm);

    var _ammo     = _has_weapon ? _weapon.ammo : 0;
    var _ammo_max = _has_weapon ? _weapon.max_ammo : 0;

    hud_panel(_wpn_x, _wpn_y, HUD_PANEL_W, _wpn_h);

    _tx = _wpn_x + _hx_pad;
    _ry = _wpn_y + HUD_PAD;

    hud_text(_tx, _ry, (_has_weapon && _weapon.reloading)
        ? "RELOADING"
        : ("AMMO " + string(floor(_ammo)) + " / " + string(_ammo_max)));
    hud_bar(_tx, _ry + HUD_LINE_H + HUD_TEXT_GAP, _ammo, _ammo_max, c_aqua);
    if (_has_weapon && _weapon.reloading) {
        var _progress = 1 - _weapon.reload_timer / max(1, _weapon.reload_total);
        hud_reload_bar(_tx, _ry + HUD_LINE_H + HUD_TEXT_GAP, _progress);
    }


    _ry += HUD_BAR_ROW_H + HUD_GAP;

    var _profile = _has_cm ? _cm.spray_profile : undefined;
    var _temp = _has_cm ? _cm.temperature_k : HUD_REF_TEMP_K;

    if (is_undefined(_profile)) {
        // No composition profile yet (empty composition or not built)
        hud_text(_tx, _ry, "Pressure   -");
        hud_text(_tx, _ry + HUD_LINE_H, "Temp       " + string(_temp) + " K");
        hud_text(_tx, _ry + HUD_LINE_H * 2, "Avg dmg    -");
    } else {
        hud_text(_tx, _ry, "Pressure                         " + string_format(_profile.pressure, 1, 1));
        hud_text(_tx, _ry + HUD_LINE_H, "Temp                               " + string(floor(_profile.temperature_k)) + " K  (" + _profile.mode + ")");
        hud_text(_tx, _ry + HUD_LINE_H * 2, "Avg dmg                         " + string_format(hud_avg_damage(_profile), 1, 1) + " /s");
    }

    // ---------------- Inventory: bottom-right ----------------
    if (_has_player) hud_inventory(_player);

    // Leave draw state clean for the next draw call
    draw_set_font(_prev_font);
    draw_set_alpha(1);
    draw_set_color(c_white);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}