// ---------------------------------------------------------------------
// Sound helpers
// Sound assets are named in the SFX_* macros. Import the files in GameMaker
// with exactly these names, or change the macro to match the asset.
// Two kinds of sound:
//   sfx_play()     : no object, plays everywhere at the same volume (UI, global events)
//   sfx_play_on()  : tied to an object's audio emitter, so it pans and fades with distance
// ---------------------------------------------------------------------
#macro SFX_SPRAY_LOOP     snd_spray_loop   // sprayer hiss, looped while spraying
#macro SFX_IGNITE         snd_ignite       // looped while lit gas is being sprayed
#macro SFX_ENEMY_HIT      snd_hit_1        // damage dealt to an enemy
#macro SFX_PLAYER_HIT     snd_hit_1        // damage dealt to the player

#macro SFX_SPRAY_GAIN        0.6     // volume of the spray loop (0 to 1)
#macro SFX_IGNITE_GAIN       0.8     // volume of the ignition loop (0 to 1)

#macro SFX_FOOTSTEP            snd_footstep   // looped while an object is walking
#macro SFX_FOOTSTEP_GAIN       0.5            // volume of the footstep loop (0 to 1)
#macro SFX_FOOTSTEP_MIN_MOVE   0.1            // px moved in one step to count as walking
#macro SFX_FOOTSTEP_STOP_FRAMES 3             // frames standing still before the loop stops
#macro SFX_FOOTSTEP_PITCH_MIN   0.8           // pitch of the footstep loop at slow movement
#macro SFX_FOOTSTEP_PITCH_MAX   1.5           // pitch of the footstep loop at full speed
#macro SFX_FOOTSTEP_SPEED_REF   2.0           // px moved per step for the top pitch (about sprint speed)
#macro SFX_FOOTSTEP_PITCH_SMOOTH 0.2          // how quickly the pitch follows the speed (0 to 1)
#macro SFX_SPRAY_PITCH_MIN   0.7     // pitch at the lowest spray pressure
#macro SFX_SPRAY_PITCH_MAX   1.6     // pitch at the highest spray pressure
#macro SFX_SPRAY_STOP_FRAMES 6       // frames without a shot before the spray loop stops

#macro SFX_HIT_PITCH_MIN     0.8     // pitch for the smallest hits
#macro SFX_HIT_PITCH_MAX     1.6     // pitch for the biggest hits
#macro SFX_HIT_DMG_REF       12      // damage at which a hit reaches the top pitch
#macro SFX_HIT_JITTER        0.08    // random pitch change, plus or minus (0.08 = 8%)

#macro SFX_FALLOFF_REF       80      // px: full volume within this distance of the listener
#macro SFX_FALLOFF_MAX       600     // px: no volume beyond this distance

// Plays a sound with no object attached. Returns the sound instance (for stopping or pitch changes later).
function sfx_play(_snd, _gain = 1, _pitch = 1, _priority = 0, _loop = false) {
    var _inst = audio_play_sound(_snd, _priority, _loop);
    audio_sound_gain(_inst, _gain, 0);
    audio_sound_pitch(_inst, _pitch);
    return _inst;
}

// Returns the object's own audio emitter, creating it on first use.
function sfx_emitter_get(_inst) {
    if (!variable_instance_exists(_inst, "sfx_emitter")) {
        var _em = audio_emitter_create();
        audio_emitter_falloff(_em, SFX_FALLOFF_REF, SFX_FALLOFF_MAX, 1);
        audio_emitter_gain(_em, 1);
        _inst.sfx_emitter = _em;
    }
    return _inst.sfx_emitter;
}

// Plays a sound at an object's position. It is heard from the listener's side (see sfx_set_listener).
// Returns the sound instance, or -1 if the object does not exist.
function sfx_play_on(_inst, _snd, _gain = 1, _pitch = 1, _priority = 0, _loop = false) {
    if (!instance_exists(_inst)) return -1;

    var _em = sfx_emitter_get(_inst);
    audio_emitter_position(_em, _inst.x, _inst.y, 0);

    var _s = audio_play_sound_on(_em, _snd, _loop, _priority);
    audio_sound_gain(_s, _gain, 0);
    audio_sound_pitch(_s, _pitch);
    return _s;
}

// Frees an object's emitter. Call from the object's Destroy event.
function sfx_emitter_free(_inst) {
    if (variable_instance_exists(_inst, "sfx_emitter")) {
        audio_emitter_free(_inst.sfx_emitter);
        _inst.sfx_emitter = undefined;
    }
}

// Where positioned sounds are heard from. Call once per frame, after the camera moves.
// The orientation is set explicitly so left and right match the screen (+x is right).
function sfx_set_listener(_x, _y) {
    audio_listener_position(_x, _y, 0);
    audio_listener_orientation(0, 0, -1, 0, 1, 0);   // facing into the screen, up = +y
}

// Pitch for a hit: bigger damage gives a higher pitch, with a random change so repeated hits aren't identical.
function sfx_hit_pitch(_dmg) {
    var _t = clamp(_dmg / SFX_HIT_DMG_REF, 0, 1);
    var _base = lerp(SFX_HIT_PITCH_MIN, SFX_HIT_PITCH_MAX, _t);
    return _base * random_range(1 - SFX_HIT_JITTER, 1 + SFX_HIT_JITTER);
}

// Pitch for a spray pressure: low pressure gives a low pitch, high pressure a high one.
function sfx_pressure_pitch(_pressure) {
    var _t = clamp((_pressure - SPRAY_PRESSURE_MIN) / (SPRAY_PRESSURE_MAX - SPRAY_PRESSURE_MIN), 0, 1);
    return lerp(SFX_SPRAY_PITCH_MIN, SFX_SPRAY_PITCH_MAX, _t);
}

// Called on every spray shot. Starts the spray loop if needed, sets its pitch from the
// pressure, and keeps it alive for SFX_SPRAY_STOP_FRAMES.
// _lit: gas is ignited. The ignition sound loops with the spray and stops with it.
function sfx_spray_fire(_inst, _pressure, _lit = false) {
    if (!instance_exists(_inst)) return;

    var _em = sfx_emitter_get(_inst);
    audio_emitter_position(_em, _inst.x, _inst.y, 0);

    if (!variable_instance_exists(_inst, "spray_loop") || !audio_is_playing(_inst.spray_loop)) {
        _inst.spray_loop = audio_play_sound_on(_em, SFX_SPRAY_LOOP, true, 5);
        audio_sound_gain(_inst.spray_loop, SFX_SPRAY_GAIN, 0);
    }
    audio_sound_pitch(_inst.spray_loop, sfx_pressure_pitch(_pressure));

    // Ignition loop: on while the gas is lit, off otherwise
    if (_lit) {
        if (!variable_instance_exists(_inst, "ignite_loop") || !audio_is_playing(_inst.ignite_loop)) {
            _inst.ignite_loop = audio_play_sound_on(_em, SFX_IGNITE, true, 6);
            audio_sound_gain(_inst.ignite_loop, SFX_IGNITE_GAIN, 0);
        }
    } else if (variable_instance_exists(_inst, "ignite_loop") && audio_is_playing(_inst.ignite_loop)) {
        audio_stop_sound(_inst.ignite_loop);
    }

    _inst.spray_sfx_timer = SFX_SPRAY_STOP_FRAMES;
}

// Called every step from the sprayer. Stops the spray and ignition loops once shots stop coming.
function sfx_spray_tick(_inst) {
    if (!variable_instance_exists(_inst, "spray_sfx_timer")) return;

    if (_inst.spray_sfx_timer > 0) {
        _inst.spray_sfx_timer--;
    } else {
        sfx_spray_stop(_inst);
    }
}

// Stops the spray and ignition loops now. Also called when the sprayer is destroyed.
function sfx_spray_stop(_inst) {
    if (variable_instance_exists(_inst, "spray_loop") && audio_is_playing(_inst.spray_loop)) {
        audio_stop_sound(_inst.spray_loop);
    }
    if (variable_instance_exists(_inst, "ignite_loop") && audio_is_playing(_inst.ignite_loop)) {
        audio_stop_sound(_inst.ignite_loop);
    }
    if (variable_instance_exists(_inst, "spray_sfx_timer")) _inst.spray_sfx_timer = 0;
}

// Footsteps: a looped sound while an object walks, stopped when it stops.
// Walking is detected from movement: the object moved more than SFX_FOOTSTEP_MIN_MOVE since the last step.
// _can_walk: false stops the loop regardless of movement (e.g. a dying enemy).
function sfx_footstep_tick(_inst, _can_walk) {
    if (!instance_exists(_inst)) return;

    if (!variable_instance_exists(_inst, "fs_last_x")) {
        _inst.fs_last_x = _inst.x;
        _inst.fs_last_y = _inst.y;
        _inst.fs_timer = 0;
        _inst.fs_pitch = SFX_FOOTSTEP_PITCH_MIN;
    }

    var _dist = point_distance(_inst.x, _inst.y, _inst.fs_last_x, _inst.fs_last_y);   // px moved this step = speed
    var _moved = _dist > SFX_FOOTSTEP_MIN_MOVE;
    _inst.fs_last_x = _inst.x;
    _inst.fs_last_y = _inst.y;

    if (_can_walk && _moved) {
        _inst.fs_timer = SFX_FOOTSTEP_STOP_FRAMES;

        // Faster movement, faster steps: the pitch follows the speed, eased to avoid jitter
        var _t = clamp(_dist / SFX_FOOTSTEP_SPEED_REF, 0, 1);
        var _target = lerp(SFX_FOOTSTEP_PITCH_MIN, SFX_FOOTSTEP_PITCH_MAX, _t);
        _inst.fs_pitch = lerp(_inst.fs_pitch, _target, SFX_FOOTSTEP_PITCH_SMOOTH);

        var _em = sfx_emitter_get(_inst);
        audio_emitter_position(_em, _inst.x, _inst.y, 0);

        if (!variable_instance_exists(_inst, "footstep_loop") || !audio_is_playing(_inst.footstep_loop)) {
            _inst.footstep_loop = audio_play_sound_on(_em, SFX_FOOTSTEP, true, 3);
            audio_sound_gain(_inst.footstep_loop, SFX_FOOTSTEP_GAIN, 0);
        }
        audio_sound_pitch(_inst.footstep_loop, _inst.fs_pitch);
    } else if (_inst.fs_timer > 0) {
        _inst.fs_timer--;
    } else {
        sfx_footstep_stop(_inst);
    }
}

// Stops an object's footstep loop now. Also called from its Destroy event.
function sfx_footstep_stop(_inst) {
    if (variable_instance_exists(_inst, "footstep_loop") && audio_is_playing(_inst.footstep_loop)) {
        audio_stop_sound(_inst.footstep_loop);
    }
    if (variable_instance_exists(_inst, "fs_timer")) _inst.fs_timer = 0;
}
