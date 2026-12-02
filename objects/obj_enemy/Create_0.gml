event_inherited();

// Child traits. Edit these to give each enemy type its own behaviour.
// Tracks the player from further away and replans more often.
path_profile.aggro_range   = 160;
path_profile.repath_frames = 15;

// Set to false to make this enemy move only in the four cardinal directions.
path_profile.allow_diagonal = true;

spd = 1.3;
