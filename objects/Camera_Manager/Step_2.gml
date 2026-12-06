/// @description 
// No player yet (card screen): leave the camera alone
if (!instance_exists(target)) exit;

// Get current camera position
var camX = camera_get_view_x(camera);
var camY = camera_get_view_y(camera);
var camW = camera_get_view_width(camera);
var camH = camera_get_view_height(camera);

var targetX = target.x - camW/2;
var targetY = target.y - camH/2;

// Clamp the target to room bounds
targetX = clamp(targetX, 0, room_width - camW);
targetY = clamp(targetY, 0, room_height - camH);

// Smoothly move the camera to the target position
camX = lerp(camX, targetX, CAM_SMOOTH);
camY = lerp(camY, targetY, CAM_SMOOTH);

// Zooming
var wheel = mouse_wheel_down() - mouse_wheel_up();

if (wheel != 0) {
	// Requested new width, before limits
	var newW = camW * (1 + wheel * 0.1);

	// Zoom limits: MAX_ZOOM = smallest view, MIN_ZOOM = largest view
	newW = clamp(newW, RES_W / MAX_ZOOM, RES_W / MIN_ZOOM);

	// Never show more of the room than exists
	newW = min(newW, room_width, room_height * RES_W / RES_H);

	var newH = newW * RES_H / RES_W;

	// Keep the view centred on the same spot
	camX += (camW - newW) / 2;
	camY += (camH - newH) / 2;

	camW = newW;
	camH = newH;
}

// Apply camera position
camera_set_view_pos(camera, camX, camY);
camera_set_view_size(camera, camW, camH);

// Positioned sounds are heard from the player's side
sfx_set_listener(target.x, target.y);

//Store previous
mouse_x_previous = device_mouse_x_to_gui(0);
mouse_y_previous = device_mouse_y_to_gui(0);