event_inherited()

master = Player_1

// Sprayer settings. Hold to spray.
fire_hold = true
cooldown = 5          // frames between bursts, tune this

// Reload animation. image_index is 0-based: user frame N = image_index N-1.
// Driven by hand (image_speed stays 0), so timing doesn't depend on the sprite fps.
image_index = 0;          // frame 1, the idle frame
image_speed = 0;
anim_phase = "idle";      // "idle" | "intro" | "hold" | "outro"
anim_step = 0.2;          // sprite frames per game step (0.2 = 12 frames per second at 60 fps)
anim_outro_at = 10;       // start the outro this many reload frames before the end (0.5 s)


// Reload time in seconds: 3 s, plus 1 s per 10 pressure of the current composition
reload_seconds = function() {
    var _cm = instance_find(Composition_Manager, 0);
    var _profile = instance_exists(_cm) ? _cm.spray_profile : undefined;
    var _pressure = is_undefined(_profile) ? SPRAY_PRESSURE_BASE : _profile.pressure;
    return SPRAY_RELOAD_BASE + _pressure / 20;
};

// Shot: read the cached profile from Composition_Manager, spend ammo, emit.
// The spray system does the rest and does not depend on this object.
on_fire = function() {
    var _cm = instance_find(Composition_Manager, 0);
    if (_cm == noone) return;

    var _profile = _cm.spray_profile;
    if (is_undefined(_profile)) return;

    // No ammo, no spray
    if (ammo <= 0) return;

    // Ammo cost of this shot: drain rate (per second) x time between shots (seconds)
    var _rate = SPRAY_AMMO_BASE + SPRAY_AMMO_PER_PRESSURE * _profile.pressure;
    ammo = max(0, ammo - _rate * cooldown / 60);

    var _dir = point_direction(x, y, mouse_x, mouse_y);

    var _x = x + lengthdir_x(18, _dir);
    var _y = y + lengthdir_y(18, _dir);

    var _vx = (instance_exists(master) ? master.vel_x : 0) * SPRAY_INHERIT;
    var _vy = (instance_exists(master) ? master.vel_y : 0) * SPRAY_INHERIT;

    spray_emit(_profile, _x, _y, _dir, _vx, _vy);

    // Hiss, pitched by the composition's pressure
    sfx_spray_fire(self, _profile.pressure, _profile.mode == "gas" && _profile.lit);
};