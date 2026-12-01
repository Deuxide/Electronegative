
x = master.x
y = master.y

var _dir = 0

if mouse_x < master.x {
	image_xscale = -1
	_dir = point_direction(-x, -y, -mouse_x, -mouse_y)
	image_angle = _dir
} else {
	image_xscale = 1
	_dir = point_direction(x, y, mouse_x, mouse_y)
	image_angle = _dir
}
