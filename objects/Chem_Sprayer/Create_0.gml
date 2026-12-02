event_inherited()

master = Player_1

// Sprayer settings. Hold to spray.
fire_hold = true
cooldown = 4          // frames between bursts, tune this

// Shot: read the cached profile from Composition_Manager and emit.
// The spray system does the rest and does not depend on this object.
on_fire = function() {
    var _cm = instance_find(Composition_Manager, 0);
    if (_cm == noone) return;

    var _profile = _cm.spray_profile;
    if (is_undefined(_profile)) return;

    var _dir = point_direction(x, y, mouse_x, mouse_y);

    var _x = x + lengthdir_x(18, _dir);
    var _y = y + lengthdir_y(18, _dir);

    var _vx = (instance_exists(master) ? master.vel_x : 0) * SPRAY_INHERIT;
    var _vy = (instance_exists(master) ? master.vel_y : 0) * SPRAY_INHERIT;

    spray_emit(_profile, _x, _y, _dir, _vx, _vy);
};