
x = master.x
y = master.y

var _flip = (mouse_x < master.x) ? -1 : 1;

image_xscale = _flip;
var _dir = point_direction(x * _flip, y * _flip, mouse_x * _flip, mouse_y * _flip);
image_angle = _dir

image_speed = 0