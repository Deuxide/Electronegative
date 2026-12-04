// Round flow state. Phases:
//   "cards"    : pick one of 3 elements
//   "intro"    : "WAVE N" on screen
//   "spawning" : enemies arrive in chunks
//   "fight"    : wait for every enemy to die
//   "gameover" : the player died
phase = "cards";
cards = [];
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
    wave_size = round_wave_size(wave);
    spawned = 0;
    timer = ROUND_INTRO_T;
    phase = "intro";
};
