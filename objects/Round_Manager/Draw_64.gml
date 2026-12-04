// GUI draw: round screens (cards, WAVE text, game over)
var _gw = display_get_gui_width();
var _gh = display_get_gui_height();

draw_set_color(c_white);

switch (phase) {
    case "cards":
        draw_set_halign(fa_center);
        draw_set_valign(fa_bottom);
        draw_text(_gw / 2, round_card_y() - 16, "PICK AN ELEMENT");

        for (var i = 0; i < array_length(cards); i++) {
            round_draw_card(round_card_x(i), round_card_y(), cards[i], i == hover);
        }

        if (fail_t > 0) {
            draw_set_halign(fa_center);
            draw_set_valign(fa_top);
            draw_text(_gw / 2, round_card_y() + ROUND_CARD_H + 16, "NO BOND, PICK AGAIN");
        }
        break;

    case "intro":
        draw_set_halign(fa_center);
        draw_set_valign(fa_middle);
        draw_set_alpha(clamp(timer / ROUND_INTRO_FADE_T, 0, 1));
        draw_text_transformed(_gw / 2, _gh / 2, "WAVE " + string(wave), 4, 4, 0);
        break;

    case "gameover":
        draw_set_halign(fa_center);
        draw_set_valign(fa_middle);
        draw_text_transformed(_gw / 2, _gh / 2 - 20, "GAME OVER", 4, 4, 0);
        draw_text(_gw / 2, _gh / 2 + 40, "ENTER to restart");
        break;
}

draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_alpha(1);
draw_set_color(c_white);
