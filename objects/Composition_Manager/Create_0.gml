store();

composition = composition_create();

randomise()

_a = 0
_b = 20

temperature_k = SPRAY_BASE_TEMP_K;

// Cached spray profile. Rebuilt when the composition or temperature changes.
spray_profile = undefined;
profile_dirty = true;

alarm[0] = 60;