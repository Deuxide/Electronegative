// Round flow state. Phases:
//   "cards"    : upgrade waves show 3 upgrades first, then 3 elements
//                (the pre-game screen is 3 elements)
//   "intro"    : "WAVE N" on screen
//   "spawning" : enemies arrive in chunks
//   "fight"    : wait for every enemy to die
//   "gameover" : the player died
phase = "cards";
cards = [];
card_stage = "element";   // "upgrade" (3 upgrade cards) or "element" (3 elements)
hover = -1;          // card under the mouse, -1 for none
fail_t = 0;          // frames left on the "no bond" note
wave = 0;
wave_size = 0;
spawned = 0;
timer = 0;
player_spawned = false;

// Starts the next wave: count it and show the WAVE text
round_start_wave = function() {
    wave++;
    // New lamp layout for every wave
    var _ctl = instance_find(obj_bsp_controller, 0);
    if (_ctl != noone && _ctl.current_floor != undefined) bsp_reroll_room_lights(_ctl.current_floor);
    wave_size = round_wave_size(wave);
    spawned = 0;
    timer = ROUND_INTRO_T;
    phase = "intro";
};
