if (keyboard_check(vk_right)) game_restart();

if (profile_dirty) {
    spray_profile = spray_profile_from_composition(composition, temperature_k);
    profile_dirty = false;
}