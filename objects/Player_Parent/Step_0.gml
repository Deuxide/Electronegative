var _up = keyboard_check(up);
var _down = keyboard_check(down);
var _left = keyboard_check(left);
var _right = keyboard_check(right);

var _dx = _right - _left;
var _dy = _down - _up;

var _len = sqrt(_dx * _dx + _dy * _dy);

if (_len > 0) {
    _dx /= _len;
    _dy /= _len;
}

x += _dx * spd;
y += _dy * spd;