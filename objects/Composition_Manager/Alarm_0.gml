if (_a < _b) {

    var _meow = get_random_element(global.gaseous_elements);

    composition_add(composition, _meow[1], "gas");
    profile_dirty = true;   // rebuild the spray profile on the next step
    _a += 1;

    alarm[0] = 10; // wait 20 frames before next addition
}