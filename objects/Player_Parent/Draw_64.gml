
var _up = keyboard_check(up);
var _down =  keyboard_check(down);
var _left =  keyboard_check(left);
var _right =  keyboard_check(right);

var _dx = (_right - _left) * spd;
var _dy = (_down - _up) * spd;

//draw_text(10, 10, _dx)