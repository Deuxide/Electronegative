// Enemy base. Planning and movement use the mp_grid through the path resource.
// Children change traits in their own Create (after event_inherited()).

spd = 1.2;               // path speed, px per step
hp = 10;                 // kept for the spray system; enemies cannot attack yet
depth = 9;               // just under the player (10)
sprite_idle = noone;     // no sprite yet: Draw uses a placeholder circle

path_profile = enemy_default_profile();
path = path_add();       // planned route, followed with path_start (freed in Destroy)

state = "idle";          // "idle" | "wander" | "chase"
path_timer = 0;          // frames until the next chase repath
wait_timer = irandom_range(0, 60);
home_x = x;
home_y = y;
