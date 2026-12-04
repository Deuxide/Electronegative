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

var _dt = delta_time / 1000000;   // seconds since last frame

// Sprint lockout: stamina at 0 locks sprint until it refills to half
if (stamina <= 0) sprint_locked = true;
if (sprint_locked && stamina >= stamina_max / 2) sprint_locked = false;

// Sprint needs the key held and no lockout
var _sprint = keyboard_check(sprint) && !sprint_locked;

var _sprmult = _sprint ? sprintmult : 1;

var _spdx = _dx * spd * _sprmult;
var _spdy = _dy * spd * _sprmult;

// Actual speed this frame. Stamina only drains when moving faster than normal walking.
var _cur_speed = point_distance(0, 0, _spdx, _spdy);

if (_cur_speed > spd) {
    stamina -= stamina_drain * _dt;
} else {
    stamina += stamina_regen * _dt;
}
stamina = clamp(stamina, 0, stamina_max);

move_and_collide(_spdx, _spdy, [Outer_walls, obj_bsp_wall, obj_bsp_wall_h]);

if (abs(_spdx) > 0 || abs(_spdy) > 0) {
    sprite_index = sprite_walk;
} else {
    sprite_index = sprite_idle;
}

image_speed = _sprmult;

if (_spdx > 0) { image_xscale = 1; }
if (_spdx < 0) { image_xscale = -1; }

vel_x = x - xprevious;
vel_y = y - yprevious;