// Main menu drawing: molecules first (behind everything), then uppercase text in the bitmap font, black panels at HUD opacity
mol_draw_all();
var _gw = display_get_gui_width();
var _gh = display_get_gui_height();
var _prev_font = draw_get_font();

draw_set_font(HUD_FONT);
draw_set_alpha(1);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);

if (screen == "main") {
    draw_set_color(c_white);
    draw_text_transformed(_gw / 2, _gh * 0.3, "ELECTRO-NEGATIVE", 4, 4, 0);

    for (var i = 0; i < array_length(options); i++) {
        var _b = button_rect(i);
        hud_panel(_b.x1, _b.y1, btn_w, btn_h);
        draw_set_color(i == selected ? c_white : c_gray);
        draw_text((_b.x1 + _b.x2) / 2, (_b.y1 + _b.y2) / 2, options[i]);
    }
} else {
    // Controls only: action on the left, key on the right
    var _rows = [
        ["MOVE", "W A S D"],
        ["SPRINT", "SHIFT"],
        ["FIRE", "LEFT MOUSE"],
        ["RELOAD", "R"],
        ["USE ITEM", "HOLD 1-4"],
		["RESTART", "RIGHT ARROW"],
        ["BACK", "ESC"]
    ];
    var _row_h = 22;
    var _pw = 300;
    var _ph = array_length(_rows) * _row_h + 24;
    var _px = _gw / 2 - _pw / 2;
    var _py = _gh / 2 - _ph / 2;
    hud_panel(_px, _py, _pw, _ph);

    draw_set_valign(fa_top);
    for (var j = 0; j < array_length(_rows); j++) {
        var _ty = _py + 12 + j * _row_h;
        draw_set_color(c_white);
        draw_set_halign(fa_left);
        draw_text(_px + 14, _ty, _rows[j][0]);
        draw_set_color(c_silver);
        draw_set_halign(fa_right);
        draw_text(_px + _pw - 14, _ty, _rows[j][1]);
    }
}

draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_color(c_white);
draw_set_font(_prev_font);
