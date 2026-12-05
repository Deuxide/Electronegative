event_inherited();

// Child traits. Edit these to give each enemy type its own behaviour.
// Tracks the player from further away and replans more often.
path_profile.aggro_range   = 432;
path_profile.repath_frames = 15;

// Set to false to make this enemy move only in the four cardinal directions.
path_profile.allow_diagonal = true;

spd = 1;
weight = 5;

// Melee: walk up, hit the player once, back off, come back and hit again.
melee_dmg = 1;              // hp taken from the player per hit
melee_range = 16;           // px, centre to centre
melee_backoff = 96;         // px away from the player that the back-off aims for
melee_retreat_frames = 120;  // longest a back-off lasts, in frames (about 1.5 s)
melee_retreat = 0;          // frames left in the back-off
melee_moving = false;       // true while a back-off path is being walked
