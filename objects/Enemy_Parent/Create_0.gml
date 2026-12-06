// Enemy base. Planning and movement use the mp_grid through the path resource.
// Children change traits in their own Create (after event_inherited()).

spd = 1;               // base path speed, px per step (scaled by personality)
hp = 10;                 // enemies die at 0 hp (effects do the damage)
status = [];             // active effects, see Status.gml
armor = 0;              // base armor, weakened by corrode (nothing takes armor-reduced hits yet)
attack = 1;             // base attack multiplier, weakened by corrode (enemies can't attack yet)
weight = 1             // determine the knockback effect


flash_timer = 0;        // frames of white flash left, set when hp drops
hp_flash_ref = hp;       // hp at the last flash, so the flash waits for a real drop
depth = 9;               // just under the player (10)
sprite_idle = noone;     // no sprite yet: Draw uses a placeholder circle

path_profile = enemy_default_profile();
personality = enemy_roll_personality();   // this enemy's own speed, wobble, aim and idle feel
path = path_add();       // planned route, followed with path_start (freed in Destroy)

state = "idle";          // "idle" | "wander" | "chase"
path_timer = irandom(path_profile.repath_frames);   // stagger repaths between enemies
wait_timer = irandom_range(0, 60);
home_x = x;
home_y = y;
burn_timer = 0;          // frames until a burning enemy picks its next run
burn_moving = false;     // was a burn run still moving last frame (to spot a finished run)

wander_frames = 0;       // frames since the current wander started

dmg_acc = 0;             // damage taken but not yet shown as a number
dmg_timer = 0;           // frames since the last damage number
dmg_pops = [];           // damage numbers on screen: { val, age }

dying = false;           // true once hp hits 0: the enemy spins, then is removed
dying_dir = 0;           // spin direction in degrees (-90 or 90)
dying_frames = 0;        // frames since death started

kb_x = 0;                // current knockback speed (px per step)
kb_y = 0;