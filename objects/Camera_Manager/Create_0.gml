/// @description 
//Resolution
#macro RES_W 1728
#macro RES_H 972
#macro RES_SCALE 1

#macro DEFAULT_ZOOM 6
#macro MIN_ZOOM 3.5
#macro MAX_ZOOM 7 

#macro CAM_SMOOTH 0.1

// Enable views
view_enabled = true;
view_visible[0] = true;

// Create camera
camera = camera_create_view(0, 0, RES_W / DEFAULT_ZOOM, RES_H / DEFAULT_ZOOM);

target = noone;   // set when the player spawns (Round_Manager)

view_set_camera(0, camera);

// Resize window & application surface
window_set_size(RES_W * RES_SCALE, RES_H * RES_SCALE);
surface_resize(application_surface, RES_W * RES_SCALE, RES_H * RES_SCALE);

display_set_gui_size(RES_W, RES_H);

// Center window
var display_width = display_get_width();
var display_height = display_get_height();

var window_width = RES_W * RES_SCALE;
var window_height = RES_H * RES_SCALE;

window_set_position(display_width/2 - window_width/2, display_height/2 - window_height/2);

// Mouse previous
mouse_x_previous = device_mouse_x_to_gui(0);
mouse_y_previous = device_mouse_y_to_gui(0);

_maw = false;

// Realtime lighting (Lighting.gml): dark unless a light is on
light_system_ensure();