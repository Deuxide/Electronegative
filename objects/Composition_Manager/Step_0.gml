var _old_temperature = temperature_k;

if (keyboard_check(vk_up))   temperature_k += 20;
if (keyboard_check(vk_down)) temperature_k = max(0, temperature_k - 20);
if (keyboard_check(vk_right)) game_restart()

if (temperature_k != _old_temperature) profile_dirty = true;

if (profile_dirty) {
    spray_profile = spray_profile_from_composition(composition, temperature_k);
    profile_dirty = false;
}