store();

composition = composition_create();
composition_add(composition, "C", "gas");   // every run starts with Carbon

composition_add(composition, "F", "gas");
composition_add(composition, "F", "gas");
composition_add(composition, "H", "gas");


randomise();

temperature_k = SPRAY_BASE_TEMP_K;

// Cached spray profile. Rebuilt when the composition or temperature changes.
spray_profile = undefined;
profile_dirty = true;
