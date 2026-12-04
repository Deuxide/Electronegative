
// the porbability generator for the rarity
function rarity_probability(x) {
    if (x <= 5.94737) {
        return -((x - 1) * (x - 1)) / (104 + ((1 + sqrt(5)) / 2)) + 0.9;
    }

    return ((x - 20) * (x - 20)) / 300 + 0.01;
}



function get_random_element(_elements) {
    var _total_weight = 0;

    // Calculate total weight
    for (var i = 0; i < array_length(_elements); i++) {
        _total_weight += rarity_probability(_elements[i][4]);
    }

    if (_total_weight <= 0) return undefined;

    // Pick a random point within the total weight
    var _roll = random(_total_weight);

    // Find the element that occupies that point
    for (var i = 0; i < array_length(_elements); i++) {
        _roll -= rarity_probability(_elements[i][4]);

        if (_roll <= 0) {
            return _elements[i];
        }
    }

    return _elements[array_length(_elements) - 1];
}



function angle_lerp(_current, _target, _amount) {
    return _current + angle_difference(_target, _current) * _amount;
}





function draw_sprite_number(_sprite, _value, _x, _y, _spacing = 0.5, _align = 1) {
    var _str = string(_value);
    var _len = string_length(_str);

    var _width = _len * sprite_get_width(_sprite) + (_len - 1) * _spacing;

    switch (_align) {
        case 1: break;              // Left
        case 2: _x -= _width / 2; break; // Center
        case 3: _x -= _width; break;     // Right
    }

    for (var i = 1; i <= _len; i++) {
        var _digit = real(string_char_at(_str, i));
        var _frame = (_digit + 9) mod 10;

        draw_sprite(
            _sprite,
            _frame,
            _x + (i - 1) * (sprite_get_width(_sprite) + _spacing),
            _y
        );
    }
}

