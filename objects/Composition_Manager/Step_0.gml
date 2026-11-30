while _a < 20 {

	var _miaw = random_range(0, 7)
	var _meow = global.gaseous_elements[_miaw][0]
	
	composition_add(composition, _meow, "gas")
	_a += 1

}

if _a == 20 {
	composition_evaluate(composition);
	_a = 102013801
}

if (keyboard_check(vk_up))   temperature_k += 20;
if (keyboard_check(vk_down)) temperature_k = max(0, temperature_k - 20);