

spd = 1
sprintmult = 2

hp = 10
hp_max = hp
stamina = 10
stamina_max = stamina

stamina_drain = 2;    // stamina lost per second while sprinting
stamina_regen = 1;  // stamina gained per second while not sprinting
sprint_locked = false;   // true after stamina hits 0, until it refills to half

up = 0
down = 0
left = 0
right = 0
sprint = 0

sprite_idle = noone;
sprite_walk = noone;

depth = 2

// 4-slot inventory, used by holding the slot key 1-4 (see Inventory.gml)
inv_init(id);

vel_x = 0;
vel_y = 0;

// Hit reaction: an enemy calls take_hit(damage, from_x, from_y) to hurt the player
hit_kb_force = 4;        // knockback speed in px per step, pushed away from the attacker
hit_kb_decay = 0.8;      // share of the knockback speed kept each step
hit_flash_frames = 8;    // frames of white flash after a hit
kb_x = 0;                // current knockback speed
kb_y = 0;
hit_flash = 0;           // frames of white flash left

take_hit = function(_dmg, _fx, _fy) {
    if (hp <= 0) exit;                 // already dead, nothing more to take
    hp = max(0, hp - _dmg);            // never below 0
    var _dir = point_direction(_fx, _fy, x, y);   // away from the attacker
    kb_x = lengthdir_x(hit_kb_force, _dir);
    kb_y = lengthdir_y(hit_kb_force, _dir);
    hit_flash = hit_flash_frames;
    sfx_play_on(self, SFX_PLAYER_HIT, 1, 3);
};