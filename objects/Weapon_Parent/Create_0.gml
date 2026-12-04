// Generic weapon base. Used by every weapon, not only sprayers.
// Holds input, cooldown and aim. What a shot does is in on_fire (set by children).

depth = 1

master = noone;

// Input
fire_button = mb_left;     // mouse button that fires
fire_hold = true;          // true: fires while held, false: fires on press
reload_key = ord("R");   // press to reload manually

// Timing (frames)
cooldown = 0;              // frames between shots
cooldown_timer = 0;

// Shot behaviour: set by child weapons, e.g. function() { ... }
on_fire = undefined;

// Ammo pool, shown by the HUD. Nothing spends it yet.
max_ammo = 100;
ammo = max_ammo;

// Reload: starts when ammo hits 0. No firing until done.
reloading = false;
reload_timer = 0;        // frames left in the reload
reload_seconds = function() { return 1; };   // children override this

reload_total = 1;   // frames of the current reload, for the HUD progress bar

// Starts a reload, using the weapon's reload time
reload_start = function() {
    reload_total = reload_seconds() * 60;   // seconds to frames
    reload_timer = reload_total;
    reloading = true;
};