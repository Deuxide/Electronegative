mol_update_all();

if (screen == "main") {
    var _mx = device_mouse_x_to_gui(0);
    var _my = device_mouse_y_to_gui(0);
    var _n = array_length(options);

    // Hover selects a button, click runs it
    for (var i = 0; i < _n; i++) {
        var _b = button_rect(i);
        if (point_in_rectangle(_mx, _my, _b.x1, _b.y1, _b.x2, _b.y2)) {
            selected = i;
            if (mouse_check_button_pressed(mb_left)) activate(i);
        }
    }

    // Keyboard: W/S or up/down to move, ENTER to run
    if (keyboard_check_pressed(vk_up) || keyboard_check_pressed(ord("W"))) selected = (selected + _n - 1) % _n;
    if (keyboard_check_pressed(vk_down) || keyboard_check_pressed(ord("S"))) selected = (selected + 1) % _n;
    if (keyboard_check_pressed(vk_enter)) activate(selected);
} else {
    // Help: ESC, ENTER or a click goes back
    if (keyboard_check_pressed(vk_escape) || keyboard_check_pressed(vk_enter) || mouse_check_button_pressed(mb_left)) {
        screen = "main";
    }
}
