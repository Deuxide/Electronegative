// =====================================================================
// Status.gml : effects on enemies. Sprays don't damage enemies directly.
// They apply effects, and the effects do the damage or the slowing.
//
// Effect ids:
//   dot      : damage over time   (strength = damage per second, from status_dot_rate)
//   burn     : orange glow        (strength = Flammable points, no damage of its own)
//   corrode  : weakens armor and attack (strength = Corrosive + Acidic points, up to 60%)
//   slow     : move speed down    (strength = fraction, up to STATUS_SLOW_MAX)
//   dazzle   : cannot chase       (strength unused, just needs to be on)
//
// Rules:
//   - Effects don't stack. Re-applying refreshes the timer. The strength
//     is the higher of the old and new values while the effect is still on.
//   - A droplet hit gives a timed effect.
//   - Gas refreshes its effects every STATUS_GAS_CONTACT frames while the
//     enemy is inside. Leaving gas ends the effect quickly, unless the
//     effect has a linger time (poison).
// =====================================================================

#macro STATUS_GAS_CONTACT  6     // frames between gas contact checks
#macro STATUS_GAS_MARGIN   2     // extra frames a gas effect lasts past one contact check
#macro STATUS_SLOW_MAX     0.2   // a slow can never stop an enemy completely
#macro STATUS_SEC          60    // frames per second, to turn damage per second into damage per frame
#macro STATUS_DOT_MIN        5     // damage per second at the lowest damage-trait total
#macro STATUS_DOT_MAX        20    // damage per second cap (10 damage per 0.5 s)
#macro STATUS_DOT_PER_POINT  0.25  // extra damage per second for each damage-trait point
#macro GAS_SIZE_NERF_MIN   0.5   // a fully grown gas cloud keeps this fraction of its strength (1 = no nerf)

// True for effects that deal damage over time.
function status_is_dot(_id) {
    return _id == "dot";
}

// Damage per second from the combined damage-trait points
// (Flammable + Corrosive + Acidic + Toxic). More points, faster damage, up to the cap.
function status_dot_rate(_points) {
    return clamp(STATUS_DOT_MIN + STATUS_DOT_PER_POINT * _points, STATUS_DOT_MIN, STATUS_DOT_MAX);
}

// True while an effect entry is doing anything (on, or lingering).
function status_entry_active(_e) {
    return _e.timer > 0 || _e.linger_left > 0;
}

// Adds or refreshes an effect on an enemy.
//   _frames: how long the effect stays on after this application
//   _linger: how long it keeps working after it stops being refreshed (0 for none)
function status_apply(_enemy, _id, _strength, _frames, _linger) {
    if (!instance_exists(_enemy)) return;

    var _list = _enemy.status;
    for (var i = 0; i < array_length(_list); i++) {
        var _e = _list[i];
        if (_e.id == _id) {
            // A fresh effect takes the new strength. A running one keeps the stronger value.
            if (!status_entry_active(_e)) {
                _e.strength = _strength;
            } else {
                _e.strength = max(_e.strength, _strength);
            }
            _e.timer = max(_e.timer, _frames);
            _e.linger_left = max(_e.linger_left, _linger);
            return;
        }
    }

    array_push(_list, {
        id: _id,
        strength: _strength,
        timer: _frames,         // frames left while on
        linger_left: _linger    // frames left after it stops being refreshed
    });
}

// Runs once per frame for an enemy: deals damage over time and counts effects down.
function status_update(_enemy) {
    var _list = _enemy.status;

    for (var i = array_length(_list) - 1; i >= 0; i--) {
        var _e = _list[i];

        if (status_entry_active(_e) && status_is_dot(_e.id)) {
            _enemy.hp -= _e.strength / STATUS_SEC;
        }

        if (_e.timer > 0) {
            _e.timer--;
        } else if (_e.linger_left > 0) {
            _e.linger_left--;
        } else {
            array_delete(_list, i, 1);
        }
    }
}

// True if an effect with this id is on (or lingering) on the enemy.
function status_has(_enemy, _id) {
    if (!instance_exists(_enemy)) return false;

    var _list = _enemy.status;
    for (var i = 0; i < array_length(_list); i++) {
        if (_list[i].id == _id && status_entry_active(_list[i])) return true;
    }
    return false;
}

// Speed multiplier from active slow effects: 1 = normal, lower = slower.
function status_slow_mult(_enemy) {
    if (!instance_exists(_enemy)) return 1;

    var _slow = 0;
    var _list = _enemy.status;
    for (var i = 0; i < array_length(_list); i++) {
        var _e = _list[i];
        if (_e.id == "slow" && status_entry_active(_e)) {
            _slow = max(_slow, _e.strength);
        }
    }
    return 1 - clamp(_slow, 0, STATUS_SLOW_MAX);
}

// Removes effects with the given ids. Used by cleansing sprays.
function status_cleanse(_enemy, _ids) {
    if (!instance_exists(_enemy) || array_length(_ids) == 0) return;

    var _list = _enemy.status;
    for (var i = array_length(_list) - 1; i >= 0; i--) {
        if (array_contains(_ids, _list[i].id)) {
            array_delete(_list, i, 1);
        }
    }
}

// Sets an active effect's strength directly. Gas uses this, because its strength
// changes as the cloud grows, so a stronger old value must not stick around.
function status_set_strength(_enemy, _id, _strength) {
    var _list = _enemy.status;
    for (var i = 0; i < array_length(_list); i++) {
        if (_list[i].id == _id) {
            _list[i].strength = _strength;
            return;
        }
    }
}

// Called every STATUS_GAS_CONTACT frames for each enemy inside a gas particle.
// _size_mult: 1 for a fresh cloud, down to GAS_SIZE_NERF_MIN for a fully grown one.
// Refreshes the gas effects, then applies any cleansing.
function status_gas_contact(_enemy, _profile, _size_mult = 1) {
    if (!instance_exists(_enemy)) return;

    for (var i = 0; i < array_length(_profile.effects); i++) {
        var _e = _profile.effects[i];
        var _str = _e.strength * _size_mult;
        status_apply(_enemy, _e.id, _str, STATUS_GAS_CONTACT + STATUS_GAS_MARGIN, _e.linger);
        status_set_strength(_enemy, _e.id, _str);
        if (_e.id == "burn") _enemy.burn_tint = _profile.color;
    }

    status_cleanse(_enemy, _profile.cleanse);
}

// How far corrode has weakened this enemy: 0 = not at all, capped at 0.6 (60%).
// Strength is the corrode points, so each point is 2% weaker.
function status_corrode_penalty(_enemy) {
    if (!instance_exists(_enemy)) return 0;

    var _p = 0;
    var _list = _enemy.status;
    for (var i = 0; i < array_length(_list); i++) {
        var _e = _list[i];
        if (_e.id == "corrode" && status_entry_active(_e)) {
            _p = max(_p, _e.strength);
        }
    }
    return clamp(_p * 0.02, 0, 0.6);
}

// Armor and attack after corrode. Never negative, never below 40% of base.
function enemy_armor_now(_enemy) {
    return _enemy.armor * (1 - status_corrode_penalty(_enemy));
}

function enemy_attack_now(_enemy) {
    return _enemy.attack * (1 - status_corrode_penalty(_enemy));
}
