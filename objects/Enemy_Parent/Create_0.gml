// Enemy base. Movement and pathfinding live here.
// Children change traits in their own Create (after event_inherited()).

path_init_scratch();

spd = 1.2;               // px per frame
hp = 10;                 // kept for the spray system; enemies cannot attack yet
depth = 9;               // just under the player (10)
sprite_idle = noone;     // no sprite yet: Draw uses a placeholder circle

path_profile = enemy_default_profile();

state = "idle";          // "idle" | "wander" | "chase"
path = [];               // waypoints in tile coords, next one at index 0
path_timer = 0;          // frames until the next chase repath
wait_timer = irandom_range(0, 60);
stuck_timer = 0;
home_x = x;
home_y = y;
