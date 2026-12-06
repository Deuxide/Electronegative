
// the porbability generator for the rarity
function rarity_probability(x) {
    if (x <= 5.94737) {
        return -((x - 1) * (x - 1)) / (104 + ((1 + sqrt(5)) / 2)) + 0.9;
    }

    return ((x - 20) * (x - 20)) / 300 + 0.01;
}



function get_random_element(_elements) {
    var _total_weight = 0;

    // Calculate total weight
    for (var i = 0; i < array_length(_elements); i++) {
        _total_weight += rarity_probability(_elements[i][4]);
    }

    if (_total_weight <= 0) return undefined;

    // Pick a random point within the total weight
    var _roll = random(_total_weight);

    // Find the element that occupies that point
    for (var i = 0; i < array_length(_elements); i++) {
        _roll -= rarity_probability(_elements[i][4]);

        if (_roll <= 0) {
            return _elements[i];
        }
    }

    return _elements[array_length(_elements) - 1];
}



// ---------------------------------------------------------------------
// Sound helpers
// Sound assets are named in the SFX_* macros. Import the files in GameMaker
// with exactly these names, or change the macro to match the asset.
// Two kinds of sound:
//   sfx_play()     : no object, plays everywhere at the same volume (UI, global events)
//   sfx_play_on()  : tied to an object's audio emitter, so it pans and fades with distance
// ---------------------------------------------------------------------
#macro SFX_SPRAY_LOOP     snd_spray_loop   // sprayer hiss, looped while spraying
#macro SFX_ENEMY_HIT      snd_hit_enemy    // damage dealt to an enemy
#macro SFX_PLAYER_HIT     snd_hit_player   // damage dealt to the player

#macro SFX_SPRAY_GAIN       0.6     // volume of the spray loop (0 to 1)
#macro SFX_SPRAY_PITCH_MIN  0.7     // pitch at the lowest spray pressure
#macro SFX_SPRAY_PITCH_MAX  1.6     // pitch at the highest spray pressure
#macro SFX_SPRAY_STOP_FRAMES 6      // frames without a shot before the spray loop stops
#macro SFX_FALLOFF_REF      80      // px: full volume within this distance of the listener
#macro SFX_FALLOFF_MAX      600     // px: no volume beyond this distance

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
function sfx_set_listener(_x, _y) {
    audio_listener_position(_x, _y, 0);
}

// Pitch for a spray pressure: low pressure gives a low pitch, high pressure a high one.
function sfx_pressure_pitch(_pressure) {
    var _t = clamp((_pressure - SPRAY_PRESSURE_MIN) / (SPRAY_PRESSURE_MAX - SPRAY_PRESSURE_MIN), 0, 1);
    return lerp(SFX_SPRAY_PITCH_MIN, SFX_SPRAY_PITCH_MAX, _t);
}

// Called on every spray shot. Starts the spray loop if needed, sets its pitch from the
// pressure, and keeps it alive for SFX_SPRAY_STOP_FRAMES.
function sfx_spray_fire(_inst, _pressure) {
    if (!instance_exists(_inst)) return;

    var _em = sfx_emitter_get(_inst);
    audio_emitter_position(_em, _inst.x, _inst.y, 0);

    if (!variable_instance_exists(_inst, "spray_loop") || !audio_is_playing(_inst.spray_loop)) {
        _inst.spray_loop = audio_play_sound_on(_em, SFX_SPRAY_LOOP, true, 5);
        audio_sound_gain(_inst.spray_loop, SFX_SPRAY_GAIN, 0);
    }
    audio_sound_pitch(_inst.spray_loop, sfx_pressure_pitch(_pressure));
    _inst.spray_sfx_timer = SFX_SPRAY_STOP_FRAMES;
}

// Called every step from the sprayer. Stops the spray loop once shots stop coming.
function sfx_spray_tick(_inst) {
    if (!variable_instance_exists(_inst, "spray_sfx_timer")) return;

    if (_inst.spray_sfx_timer > 0) {
        _inst.spray_sfx_timer--;
    } else {
        sfx_spray_stop(_inst);
    }
}

// Stops the spray loop now. Call when the sprayer is destroyed.
function sfx_spray_stop(_inst) {
    if (variable_instance_exists(_inst, "spray_loop") && audio_is_playing(_inst.spray_loop)) {
        audio_stop_sound(_inst.spray_loop);
    }
    if (variable_instance_exists(_inst, "spray_sfx_timer")) _inst.spray_sfx_timer = 0;
}



function angle_lerp(_current, _target, _amount) {
    return _current + angle_difference(_target, _current) * _amount;
}





function draw_sprite_number(_sprite, _value, _x, _y, _spacing = 0.5, _align = 1) {
    var _str = string(_value);
    var _len = string_length(_str);

    var _width = _len * sprite_get_width(_sprite) + (_len - 1) * _spacing;

    switch (_align) {
        case 1: break;              // Left
        case 2: _x -= _width / 2; break; // Center
        case 3: _x -= _width; break;     // Right
    }

    for (var i = 1; i <= _len; i++) {
        var _digit = real(string_char_at(_str, i));
        var _frame = (_digit + 9) mod 10;

        draw_sprite(
            _sprite,
            _frame,
            _x + (i - 1) * (sprite_get_width(_sprite) + _spacing),
            _y
        );
    }
}

