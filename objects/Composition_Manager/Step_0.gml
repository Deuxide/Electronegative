if _a == _b {
	composition_evaluate(composition);
	_a = 102013801
}

if (keyboard_check(vk_up))   temperature_k += 20;
if (keyboard_check(vk_down)) temperature_k = max(0, temperature_k - 20);
if (keyboard_check(vk_right)) game_restart()