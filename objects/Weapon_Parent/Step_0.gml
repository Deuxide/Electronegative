// Input, cooldown, reload and shot dispatch. No weapon-specific logic here.

if (cooldown_timer > 0) cooldown_timer--;

// Manual reload: press the reload key when there is ammo to refill
if (!reloading && max_ammo > 0 && ammo < (max_ammo * 0.8) && keyboard_check_pressed(reload_key)) {
    reloading = true;
    reload_timer = reload_seconds() * 60;   // seconds to frames
}

// Reloading: count down, refill when done. No firing meanwhile.
if (reloading) {
    reload_timer--;
    if (reload_timer <= 0) {
        reloading = false;
        ammo = max_ammo;
    }
    exit;
}

// Out of ammo: start an automatic reload
if (max_ammo > 0 && ammo <= 0) {
    reloading = true;
    reload_timer = reload_seconds() * 60;
    exit;
}

var _pressed = fire_hold
    ? mouse_check_button(fire_button)
    : mouse_check_button_pressed(fire_button);

if (_pressed && cooldown_timer <= 0 && is_callable(on_fire)) {
    on_fire();
    cooldown_timer = cooldown;
}