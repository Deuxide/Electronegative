event_inherited();

// Child traits. Edit these to give each enemy type its own routing.
// Hallway-shy: hallway tiles cost more, so it prefers rooms and doors.
path_profile.cost_corridor = 2.5;
path_profile.cost_door     = 1.5;

// Tracks the player from further away and replans more often.
path_profile.aggro_range   = 160;
path_profile.repath_frames = 15;

spd = 1.3;
