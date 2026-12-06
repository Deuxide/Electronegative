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

// Runs one menu option.
activate = function(_i) {
    switch (options[_i]) {
        case "PLAY": room_goto(Game); break;
        case "HELP": screen = "help"; break;
        case "QUIT": game_end(); break;
    }
};
