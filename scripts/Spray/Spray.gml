// =====================================================================
// Spray.gml : standalone spray system.
// Knows nothing about weapons or the Chem_Sprayer object. Any weapon can
// call spray_emit() with a profile. Profiles come from the composition.
// Physical state (gas / liquid / solid) comes from temperature, see
// composition_phase() in Composition.gml.
//
// Liquid: small droplets that stop, fade out, and die. Stop at walls.
// Gas: slow particles that grow, slide along walls, damage what is inside,
//      and fade out after a while.
//
// Hits apply effects to enemies (see Status.gml). Sprays never deal damage directly.
// =====================================================================

#macro SPRAY_MAX_DROPLETS   4000
#macro SPRAY_MAX_GAS        4000

#macro SPRAY_SIZE           3       // half-size of a liquid droplet, px
#macro SPRAY_LIQUID_DRAG    0.96    // liquid speed multiplier per frame
#macro SPRAY_GAS_DRAG       0.94    // gas speed multiplier per frame
#macro SPRAY_MIN_SPEED      0.01    // below this speed: liquid starts fading, particles come to rest
#macro SPRAY_LIQUID_FADE    60      // frames to fade out (1 second at 60 FPS)

#macro SPRAY_LIQUID_SPIN    4       // max spin per frame, degrees
#macro SPRAY_GAS_SPIN       1       // max spin per frame, degrees

#macro SPRAY_GAS_ALPHA      0.25    // max opacity of gas
#macro SPRAY_GAS_FADE       0.3     // fraction of a gas particle's life spent fading out at the end
#macro SPRAY_GAS_BOB        0.15    // gas size pulse, fraction of its size (0.15 = ±15%)
#macro SPRAY_GAS_BOB_SPEED  2       // gas pulse speed, degrees per frame
#macro SPRAY_GAS_ENEMY_DRAG 0.5     // gas speed multiplier per frame while touching an enemy (normal gas drag is 0.94)

#macro SPRAY_NOISE_HUE      2       // max hue shift per droplet, 0-255 scale
#macro SPRAY_NOISE_SV       0.05    // max saturation/brightness shift, 0-1

#macro SPRAY_INHERIT        1.0     // fraction of the player's velocity the spray inherits

#macro SPRAY_BATCH_SQUARES  1000    // squares per primitive batch when drawing
#macro GAS_TRAIT_MULT      0.75    // gas compositions: every effect strength is multiplied by this
#macro FLAM_IGNITE_BASE_K    750    // a Flammable composition ignites at this temperature (K)
#macro FLAM_IGNITE_PER_POINT 10     // each Flammable point lowers the ignition temperature by this many K
#macro FLAM_IGNITE_MIN_K     400    // ignition temperature never goes below this
#macro GAS_BURN_LIFE_MULT    0.15   // gas life multiplier when Flammable is lit (ignition temp reached)

// Weapon numbers from the composition (tuning)
#macro SPRAY_BASE_TEMP_K  300   // fixed base temperature (K); Reactive and Disinfectant shift it
#macro SPRAY_TEMP_PER_REACTIVE      15    // K added per Reactive point
#macro SPRAY_TEMP_PER_DISINFECTANT  0.5    // K removed per Disinfectant point
#macro SPRAY_PRESSURE_BASE          10    // pressure with no bonds and no Reactive
#macro SPRAY_PRESSURE_PER_BOND      1     // pressure added per bond
#macro SPRAY_PRESSURE_PER_REACTIVE  1   // pressure added per Reactive point (negative lowers it)
#macro SPRAY_PRESSURE_MIN           10
#macro SPRAY_PRESSURE_MAX           120

// Ammo drain while spraying: ammo per second = SPRAY_AMMO_BASE + SPRAY_AMMO_PER_PRESSURE x pressure
#macro SPRAY_AMMO_BASE          8     // gives 10/s at pressure 10
#macro SPRAY_AMMO_PER_PRESSURE  0.2   // gives 20/s at pressure 60
#macro SPRAY_RELOAD_BASE  3   // seconds of reload, plus 1 s per 10 pressure


// Temperature (K) at which a Flammable total of _flam_points starts to burn.
function flam_ignition_k(_flam_points) {
    return max(FLAM_IGNITE_MIN_K, FLAM_IGNITE_BASE_K - FLAM_IGNITE_PER_POINT * _flam_points);
}


// ---- Setup ----
// Safe to call many times. Creates the global storage on first use.
function spray_system_init() {
    if (!variable_global_exists("spray_droplets")) {
        global.spray_droplets = [];
        global.spray_gas = [];
        global.spray_blockers = [obj_bsp_wall, obj_bsp_wall_h];
        global.spray_enemy_obj = asset_get_index("Enemy_Parent"); // parent index: every enemy type is hit
        global.spray_enemy_list = ds_list_create();            // reused by radius queries
    }
}


// Makes sure the object that runs spray_update() / spray_draw() exists.
function spray_ensure_system() {
    if (!instance_exists(obj_spray_system)) {
        instance_create_depth(0, 0, 0, obj_spray_system);
    }
}


// Reads one summed trait value from a composition_evaluate() result.
function spray_trait(_totals, _name) {
    return variable_struct_exists(_totals, _name) ? variable_struct_get(_totals, _name) : 0;
}


// CPK colour of an element symbol, or c_white if not found.
// Not cached between calls, because element colours change during play.
function spray_lookup_color(_symbol) {
    var _lists = [global.gaseous_elements, global.solid_elements];

    if (variable_global_exists("liquid_elements")) {
        array_push(_lists, global.liquid_elements);
    }

    for (var l = 0; l < array_length(_lists); l++) {
        var _list = _lists[l];
        var _len = array_length(_list);

        for (var i = 0; i < _len; i++) {
            var _entry = _list[i];

            if (_entry[0] == _symbol && array_length(_entry) > 6) {
                return _entry[6];
            }
        }
    }

    return c_white;
}


// Vivid blend of all element colours in the composition.
// Hues are averaged as directions around the colour wheel, weighted by
// saturation per atom, so colourful elements dominate and greys don't mute the result.
function spray_color_for(_composition) {
    var _node_count = array_length(_composition.nodes);
    if (_node_count == 0) return c_white;

    var _hx = 0;          // weighted hue vector
    var _hy = 0;
    var _w_total = 0;     // sum of saturation
    var _sat_acc = 0;     // sum of saturation x weight
    var _val_acc = 0;     // sum of value

    var _seen = {};       // symbol -> colour, for this call only

    for (var n = 0; n < _node_count; n++) {
        var _sym = _composition.nodes[n].symbol;
        var _c = _seen[$ _sym];

        if (is_undefined(_c)) {
            _c = spray_lookup_color(_sym);
            _seen[$ _sym] = _c;
        }

        var _hue = color_get_hue(_c) / 255 * 2 * pi;
        var _sat = color_get_saturation(_c) / 255;

        _hx += cos(_hue) * _sat;
        _hy += sin(_hue) * _sat;
        _w_total += _sat;
        _sat_acc += _sat * _sat;
        _val_acc += color_get_value(_c) / 255;
    }

    var _val255 = round(clamp(_val_acc / _node_count, 0, 1) * 255);

    // Everything grey: plain brightness, no hue
    if (_w_total <= 0) {
        return make_color_hsv(0, 0, _val255);
    }

    var _angle = arctan2(_hy, _hx);
    if (_angle < 0) _angle += 2 * pi;

    var _hue255 = round(_angle / (2 * pi) * 255) mod 256;
    var _sat255 = round(clamp(_sat_acc / _w_total, 0, 1) * 255);

    return make_color_hsv(_hue255, _sat255, _val255);
}


// Random small shift of a colour given as hue (0-255), saturation and brightness (0-1).
function spray_noisy_hsv(_h, _s, _v) {
    var _nh = _h + irandom_range(-SPRAY_NOISE_HUE, SPRAY_NOISE_HUE);
    _nh = ((_nh mod 256) + 256) mod 256;     // wrap around the colour wheel

    var _ns = clamp(_s + random_range(-SPRAY_NOISE_SV, SPRAY_NOISE_SV), 0, 1);
    var _nv = clamp(_v + random_range(-SPRAY_NOISE_SV, SPRAY_NOISE_SV), 0, 1);

    return make_color_hsv(_nh, round(_ns * 255), round(_nv * 255));
}


// Returns a copy of a colour with a small random shift in hue, saturation and brightness.
function spray_noisy_color(_c) {
    return spray_noisy_hsv(color_get_hue(_c),
                           color_get_saturation(_c) / 255,
                           color_get_value(_c) / 255);
}


// ---------------------------------------------------------------------
// Profile
// Turns the composition into a flat struct the emitter reads.
// All trait-to-spray mappings are tuning numbers, change them freely.
// ---------------------------------------------------------------------
// Turns the summed element traits into effects. Negative trait values count as 0 for now.
// Each effect: id, strength, frames (droplet hit length), linger (gas, after leaving).
// Damage traits (Flammable, Corrosive, Acidic, Toxic) add up into one "dot" stream.
// Each also has its own effect: burn glows, corrode weakens armor and attack.
function spray_effects_from_traits(_t, _temperature_k) {
    // Flammable only works when hot enough. Below the ignition temperature it does nothing.
    var _flam_raw = max(0, spray_trait(_t, "Flammable"));
    var _flam = (_flam_raw > 0 && _temperature_k >= flam_ignition_k(_flam_raw)) ? _flam_raw : 0;
    var _corr = max(0, spray_trait(_t, "Corrosive") + spray_trait(_t, "Acidic"));
    var _tox  = max(0, spray_trait(_t, "Toxic"));
    var _rea  = max(0, spray_trait(_t, "Reactive"));
    var _fluo = max(0, spray_trait(_t, "Fluorescence"));

    var _fx = [];

    // Burning keeps the damage going for as long as the burn lasts (1 s per Flammable point)
    var _burn_frames = _flam * STATUS_SEC;
    var _dmg_points = _flam + _corr + _tox;
    if (_dmg_points > 0) {
        array_push(_fx, {
            id: "dot",
            strength: status_dot_rate(_dmg_points),
            frames: max(60, _burn_frames),
            linger: max((_tox > 0) ? 180 : 0, _burn_frames)   // Toxic and burning keep the damage going after gas
        });
    }
	
    if (_flam > 0) array_push(_fx, { id: "burn", strength: _flam, frames: _flam * STATUS_SEC, linger: _flam * STATUS_SEC });
    if (_corr > 0) array_push(_fx, { id: "corrode", strength: _corr, frames: 60, linger: 0 });
    if (_rea  > 0) array_push(_fx, { id: "slow",    strength: min(_rea * 0.03, STATUS_SLOW_MAX), frames: 60, linger: 0 });
    if (_fluo > 0) array_push(_fx, { id: "dazzle",  strength: 1,                               frames: 60, linger: 0 });
    return _fx;
}



// Temperature the spray works at: player temperature, plus Reactive heat, minus Disinfectant cooling.
function spray_effective_temperature(_base_k, _t) {
    var _reactive = spray_trait(_t, "Reactive");
    var _disinf   = spray_trait(_t, "Disinfectant");
    return max(0, _base_k + _reactive * SPRAY_TEMP_PER_REACTIVE - _disinf * SPRAY_TEMP_PER_DISINFECTANT);
}

// Pressure from bond count and Reactive, clamped to the min and max.
function spray_pressure(_bonds, _reactive) {
    var _p = SPRAY_PRESSURE_BASE
           + _bonds * SPRAY_PRESSURE_PER_BOND
           + _reactive * SPRAY_PRESSURE_PER_REACTIVE;
    return clamp(_p, SPRAY_PRESSURE_MIN, SPRAY_PRESSURE_MAX);
}



function spray_profile_from_composition(_composition, _temperature_k) {
    var _t = composition_evaluate(_composition);

    // Effective temperature drives phase, ignition and everything below
    var _temp_k = spray_effective_temperature(_temperature_k, _t);
    var _mode = composition_phase(_temp_k);

    var _nodes = array_length(_composition.nodes);
    var _bonds = array_length(_composition.bonds);

    // Multiple bonds pierce: each extra bond order adds one pierce.
    var _pierce = 0;
    for (var b = 0; b < _bonds; b++) {
        _pierce += _composition.bonds[b].order - 1;
    }

    var _reactive = spray_trait(_t, "Reactive");
    var _toxic    = spray_trait(_t, "Toxic");

    var _pressure = spray_pressure(_bonds, _reactive);

    var _cleanse = [];   // Disinfectant does nothing for now

    // Gas is weaker overall: every effect strength is scaled down.
    var _fx = spray_effects_from_traits(_t, _temp_k);
    if (_mode == "gas") {
        for (var f = 0; f < array_length(_fx); f++) {
            _fx[f].strength *= GAS_TRAIT_MULT;
        }
    }

    // Lit Flammable: the gas burns off fast
    var _flam_raw = max(0, spray_trait(_t, "Flammable"));
    var _lit = (_flam_raw > 0 && _temp_k >= flam_ignition_k(_flam_raw));
    var _gas_life = clamp(180 + 20 * _toxic, 60, 900);
    var _gas_radius = clamp(16 + 2 * _toxic, 8, 120);
    if (_lit) {
        _gas_life = max(10, _gas_life * GAS_BURN_LIFE_MULT);
        _gas_radius = max(32, _gas_radius * GAS_BURN_LIFE_MULT * 4);
    }

    var _color = spray_color_for(_composition);
    var _fluo = max(0, spray_trait(_t, "Fluorescence"));

    return {
        mode:        _mode,                                 // "gas" | "liquid" | "solid"
        temperature_k: _temp_k,                             // effective temperature, for the HUD
        pressure:    _pressure,                             // for the HUD
        color:       _color,
        speed:      7 * log10(_pressure - 7),  // px per frame, from pressure
        range:       clamp(120 - (2 * _reactive), 40, 400), // px, higher Reactive = shorter
        spread:      clamp(_bonds, 5, 60),                  // half cone, degrees
        droplets:    clamp(1 + floor(_nodes / 2), 1, 8),    // per burst
        pierce:      max(0, _pierce),
        effects:     _fx,                                   // see Status.gml
        cleanse:     _cleanse,
        gas_radius:  _gas_radius,                           // gas: final size, px
        gas_life:    _gas_life,
        fluorescence: _fluo,                                // gas: glows when > 0 (Lighting.gml)
        lit:         _lit,                                  // gas: ignited, glows bigger and orange
        glow_on:     (_fluo > 0) || _lit                    // gas particles emit light
    };
}


// ---------------------------------------------------------------------
// Emit
// _dir is in degrees, as image_angle. Returns false if nothing was sprayed.
// _inherit_vx / _inherit_vy add the player's velocity to every particle.
// ---------------------------------------------------------------------
function spray_emit(_profile, _x, _y, _dir, _inherit_vx = 0, _inherit_vy = 0) {
    spray_system_init();

    if (_profile.mode == "solid") {
        show_debug_message("[spray] solid compositions are not sprayable yet");
        return false;
    }

    spray_ensure_system();

    var _is_gas = (_profile.mode == "gas");
    var _count;

    if (_is_gas) {
        // Gas: when full, remove the oldest (front of the array) to make room.
        // Don't call spray_emit() from spray_on_hit(): this shifts the array.
        _count = min(_profile.droplets, SPRAY_MAX_GAS);
        var _excess = array_length(global.spray_gas) + _count - SPRAY_MAX_GAS;
        if (_excess > 0) array_delete(global.spray_gas, 0, _excess);
    } else {
        // Liquid: when full, new droplets are skipped
        _count = min(_profile.droplets, SPRAY_MAX_DROPLETS - array_length(global.spray_droplets));
    }

    // Same for every particle in this burst, so compute once
    var _h = color_get_hue(_profile.color);
    var _s = color_get_saturation(_profile.color) / 255;
    var _v = color_get_value(_profile.color) / 255;

    repeat (_count) {
        var _a = _dir + random_range(-_profile.spread, _profile.spread);
        var _spd = _profile.speed * random_range(0.85, 1.15);
        var _vx = lengthdir_x(_spd, _a) + _inherit_vx;
        var _vy = lengthdir_y(_spd, _a) + _inherit_vy;
        var _color = spray_noisy_hsv(_h, _s, _v);

        if (_is_gas) {
            array_push(global.spray_gas, {
                x: _x,
                y: _y,
                vx: _vx,
                vy: _vy,
                age: 0,
                life: _profile.gas_life,
                max_r: max(SPRAY_SIZE, _profile.gas_radius),
                half: SPRAY_SIZE,                        // current half-size, set in update
                color: _color,
                angle: random(360),
                spin: random_range(-SPRAY_GAS_SPIN, SPRAY_GAS_SPIN),
                bob_phase: random(360),
                tick: 0,
                profile: _profile
            });
        } else {
            array_push(global.spray_droplets, {
                x: _x,
                y: _y,
                vx: _vx,
                vy: _vy,
                color: _color,
                life: _profile.range / _profile.speed,   // frames, safety cap on travel
                fade: -1,                                // -1 = not fading, otherwise frames faded
                angle: random(360),
                spin: random_range(-SPRAY_LIQUID_SPIN, SPRAY_LIQUID_SPIN),
                pierce_left: _profile.pierce,
                hit_ids: undefined,                      // array created on first hit
                profile: _profile
            });
        }
    }

    return true;
}


// ---------------------------------------------------------------------
// Queries (no enemy dependency: returns noone or [] when no enemy object exists)
// ---------------------------------------------------------------------
function spray_find_enemy(_x, _y) {
    spray_system_init();

    if (global.spray_enemy_obj == -1) return noone;
    return instance_position(_x, _y, global.spray_enemy_obj);
}


function spray_find_enemies_in_radius(_x, _y, _r) {
    spray_system_init();

    if (global.spray_enemy_obj == -1) return [];

    var _list = global.spray_enemy_list;
    ds_list_clear(_list);

    var _count = collision_circle_list(_x, _y, _r, global.spray_enemy_obj, true, true, _list, false);
    var _result = array_create(_count);   // a copy, so spray_on_hit() may query again safely

    for (var i = 0; i < _count; i++) {
        _result[i] = _list[| i];
    }

    return _result;
}


// True if a square of half-size _h centred on (_x, _y) overlaps a wall (bounding box).
function spray_rect_blocked(_x, _y, _h) {
    var _x1 = _x - _h;
    var _y1 = _y - _h;
    var _x2 = _x + _h;
    var _y2 = _y + _h;

    for (var i = array_length(global.spray_blockers) - 1; i >= 0; i--) {
        if (collision_rectangle(_x1, _y1, _x2, _y2,
                global.spray_blockers[i], false, true) != noone) {
            return true;
        }
    }

    return false;
}


// Current half-size of a gas particle: grows from liquid size to max_r over its life.
function spray_gas_half(_g) {
    var _progress = clamp(_g.age / max(1, _g.life), 0, 1);
    return lerp(SPRAY_SIZE, _g.max_r, _progress);
}


// Moves a gas particle and slides it along walls: each axis is tried on its own,
// and an axis that hits a wall stops, while the other axis keeps going.
// An axis at rest skips its wall check. Uses _g.half, so set that first.
function spray_gas_move(_g) {
    if (_g.vx != 0) {
        var _nx = _g.x + _g.vx;
        if (spray_rect_blocked(_nx, _g.y, _g.half)) {
            _g.vx = 0;
        } else {
            _g.x = _nx;
        }
    }

    if (_g.vy != 0) {
        var _ny = _g.y + _g.vy;
        if (spray_rect_blocked(_g.x, _ny, _g.half)) {
            _g.vy = 0;
        } else {
            _g.y = _ny;
        }
    }
}


// ---------------------------------------------------------------------
// Hit hook
// The only function that acts on enemies. Connect it when the enemy system exists.
// ---------------------------------------------------------------------
function spray_on_hit(_enemy, _profile) {
    if (!instance_exists(_enemy)) return;

    for (var i = 0; i < array_length(_profile.effects); i++) {
        var _e = _profile.effects[i];
        status_apply(_enemy, _e.id, _e.strength, _e.frames, 0);   // droplets don't linger
        if (_e.id == "burn") _enemy.burn_tint = _profile.color;
    }

    status_cleanse(_enemy, _profile.cleanse);
}


// ---------------------------------------------------------------------
// Update (called from obj_spray_system Step)
// Dead particles are removed by compacting each array in one pass
// (order is kept), instead of calling array_delete() for each one.
// ---------------------------------------------------------------------
function spray_update() {
    spray_system_init();

    // Skip all enemy queries when there is nothing to hit
    var _enemy_obj = global.spray_enemy_obj;
    var _has_enemy = (_enemy_obj != -1) && instance_exists(_enemy_obj);

    spray_update_droplets(_has_enemy, _enemy_obj);
    spray_update_gas(_has_enemy, _enemy_obj);
}


function spray_update_droplets(_has_enemy, _enemy_obj) {
    var _total = array_length(global.spray_droplets);
    if (_total == 0) return;

    var _min_sq = SPRAY_MIN_SPEED * SPRAY_MIN_SPEED;
    var _max_x = room_width + 32;
    var _max_y = room_height + 32;
    var _keep = 0;

    for (var i = 0; i < _total; i++) {
        var _d = global.spray_droplets[i];

        _d.vx *= SPRAY_LIQUID_DRAG;
        _d.vy *= SPRAY_LIQUID_DRAG;

        var _stopped = (_d.vx * _d.vx + _d.vy * _d.vy) < _min_sq;
        var _moving = !_stopped;

        if (_moving) {
            _d.x += _d.vx;
            _d.y += _d.vy;
        } else {
            _d.vx = 0;
            _d.vy = 0;
        }

        _d.life--;
        _d.angle += _d.spin;

        // Stopped or out of range: fade out, then die
        if (_d.fade < 0 && (_stopped || _d.life <= 0)) {
            _d.fade = 0;
        }

        if (_d.fade >= 0) {
            _d.fade++;
            if (_d.fade >= SPRAY_LIQUID_FADE) continue;   // not kept = removed
        } else if (_has_enemy) {
            // Hits. Fading droplets don't hit.
            var _enemy = instance_position(_d.x, _d.y, _enemy_obj);

            if (_enemy != noone) {
                if (is_undefined(_d.hit_ids)) _d.hit_ids = [];

                if (!array_contains(_d.hit_ids, _enemy)) {
                    array_push(_d.hit_ids, _enemy);
                    spray_on_hit(_enemy, _d.profile);

                    if (_d.pierce_left <= 0) continue;     // consumed
                    _d.pierce_left--;
                }
            }
        }

        // A droplet at rest already passed these checks when it last moved
        if (_moving) {
            if (_d.x < -32 || _d.y < -32 || _d.x > _max_x || _d.y > _max_y) continue;
            if (spray_rect_blocked(_d.x, _d.y, SPRAY_SIZE)) continue;   // liquid stops at walls
        }

        global.spray_droplets[_keep++] = _d;
    }

    // Keep anything spray_on_hit() may have added during the loop
    var _end = array_length(global.spray_droplets);
    for (var j = _total; j < _end; j++) {
        global.spray_droplets[_keep++] = global.spray_droplets[j];
    }

    array_resize(global.spray_droplets, _keep);
}


// True if the gas particle's square overlaps an enemy (bounding box).
function spray_gas_touching_enemy(_g, _enemy_obj) {
    return collision_rectangle(_g.x - _g.half, _g.y - _g.half,
        _g.x + _g.half, _g.y + _g.half, _enemy_obj, false, true) != noone;
}



function spray_update_gas(_has_enemy, _enemy_obj) {
    var _total = array_length(global.spray_gas);
    if (_total == 0) return;

    var _min_sq = SPRAY_MIN_SPEED * SPRAY_MIN_SPEED;
    var _max_x = room_width + 64;
    var _max_y = room_height + 64;
    var _keep = 0;

    for (var i = 0; i < _total; i++) {
        var _p = global.spray_gas[i];

        _p.age++;
        _p.angle += _p.spin;
        _p.bob_phase += SPRAY_GAS_BOB_SPEED;
        _p.half = spray_gas_half(_p);

        if (_p.vx != 0 || _p.vy != 0) {
            // Touching an enemy: slow down hard so the gas stays on it
            var _touching = _has_enemy && spray_gas_touching_enemy(_p, _enemy_obj);
            var _drag = _touching ? SPRAY_GAS_ENEMY_DRAG : SPRAY_GAS_DRAG;

            _p.vx *= _drag;
            _p.vy *= _drag;

            if (_p.vx * _p.vx + _p.vy * _p.vy < _min_sq) {
                _p.vx = 0;     // at rest: no more wall checks
                _p.vy = 0;
            } else {
                spray_gas_move(_p);
            }
        }

        // Damage ticks: everything inside the particle's area
        _p.tick++;

        if (_p.tick >= STATUS_GAS_CONTACT) {
            _p.tick = 0;

            if (_has_enemy) {
                // The bigger the cloud, the weaker its effects (see GAS_SIZE_NERF_MIN)
                var _size_t = clamp((_p.half - SPRAY_SIZE) / max(1, _p.max_r - SPRAY_SIZE), 0, 1);
                var _size_mult = lerp(1, GAS_SIZE_NERF_MIN, _size_t);

                var _targets = spray_find_enemies_in_radius(_p.x, _p.y, _p.half);
                var _n = array_length(_targets);

                for (var e = 0; e < _n; e++) {
                    status_gas_contact(_targets[e], _p.profile, _size_mult);
                }
            }
        }

        if (_p.age >= _p.life) continue;
        if (_p.x < -64 || _p.y < -64 || _p.x > _max_x || _p.y > _max_y) continue;

        global.spray_gas[_keep++] = _p;
    }

    var _end = array_length(global.spray_gas);
    for (var j = _total; j < _end; j++) {
        global.spray_gas[_keep++] = global.spray_gas[j];
    }

    array_resize(global.spray_gas, _keep);
}


// ---------------------------------------------------------------------
// Draw (called from obj_spray_system Draw, world space)
// All squares go into shared triangle lists, one batch per
// SPRAY_BATCH_SQUARES squares, instead of one primitive per square.
// ---------------------------------------------------------------------

// Draws a square rotated by _angle (degrees), centred on (_x, _y).
// One primitive per square, as in the original version.
function spray_draw_rotated_square(_x, _y, _half, _angle) {
    var _r = _half * 1.41421356;
    draw_primitive_begin(pr_trianglefan);

    for (var k = 0; k < 4; k++) {
        var _ca = _angle + 45 + k * 90;
        draw_vertex(_x + lengthdir_x(_r, _ca), _y + lengthdir_y(_r, _ca));
    }

    draw_primitive_end();
}


function spray_draw() {
    spray_system_init();

    // Gas first, under the liquid. Grows, pulses, and fades at the end of its life.
    for (var g = 0; g < array_length(global.spray_gas); g++) {
        var _p = global.spray_gas[g];
        var _progress = clamp(_p.age / max(1, _p.life), 0, 1);
        var _fade_start = 1 - SPRAY_GAS_FADE;
        var _fade_mul = (_progress <= _fade_start) ? 1 : 1 - (_progress - _fade_start) / SPRAY_GAS_FADE;
        var _half = spray_gas_half(_p) * (1 + SPRAY_GAS_BOB * dsin(_p.bob_phase));

        draw_set_color(_p.color);
        draw_set_alpha(SPRAY_GAS_ALPHA * _fade_mul);
        spray_draw_rotated_square(_p.x, _p.y, _half, _p.angle);
    }

    // Liquid droplets. Fade out when they stop.
    for (var i = 0; i < array_length(global.spray_droplets); i++) {
        var _d = global.spray_droplets[i];
        var _alpha = 1;

        if (_d.fade >= 0) {
            _alpha = 1 - (_d.fade / SPRAY_LIQUID_FADE);
        }

        draw_set_color(_d.color);
        draw_set_alpha(_alpha);
        spray_draw_rotated_square(_d.x, _d.y, SPRAY_SIZE, _d.angle);
    }

    draw_set_alpha(1);
    draw_set_color(c_white);
}