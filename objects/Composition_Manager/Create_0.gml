store();

composition = composition_create();
composition_add(composition, "C", "gas");   // every run starts with Carbon

randomise();

temperature_k = SPRAY_BASE_TEMP_K;

// Cached spray profile. Rebuilt when the composition or temperature changes.
spray_profile = undefined;
profile_dirty = true;
