if (_a < _b) {
    var _miaw = irandom(7);
    var _meow = global.gaseous_elements[_miaw][0];

    composition_add(composition, _meow, "gas");
    _a += 1;

    alarm[0] = 20; // wait 10 frames before next addition
} 