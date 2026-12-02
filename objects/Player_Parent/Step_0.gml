var _up = keyboard_check(up);
var _down = keyboard_check(down);
var _left = keyboard_check(left);
var _right = keyboard_check(right);
var _sprint = keyboard_check(sprint)

var _dx = _right - _left;
var _dy = _down - _up;

var _len = sqrt(_dx * _dx + _dy * _dy);

if (_len > 0) {
    _dx /= _len;
    _dy /= _len;
}

var _sprmult = 1
if _sprint { _sprmult = sprintmult } else { _sprmult = 1 }

var _spdx = _dx * spd * _sprmult
var _spdy = _dy * spd * _sprmult

move_and_collide(_spdx, _spdy, [Outer_walls, obj_bsp_wall, obj_bsp_wall_h])

if abs(_spdx) > 0 ||abs( _spdy) > 0 {
	sprite_index = sprite_walk
} else {
	sprite_index = sprite_idle
}

image_speed = _sprmult

if _spdx > 0 { image_xscale = 1 }
if _spdx < 0 { image_xscale = -1 }



vel_x = x - xprevious;
vel_y = y - yprevious;