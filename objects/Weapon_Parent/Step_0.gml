// Input, cooldown and shot dispatch. No weapon-specific logic here.

if (cooldown_timer > 0) cooldown_timer--;

var _pressed = fire_hold
    ? mouse_check_button(fire_button)
    : mouse_check_button_pressed(fire_button);

if (_pressed && cooldown_timer <= 0 && is_callable(on_fire)) {
    on_fire();
    cooldown_timer = cooldown;
}