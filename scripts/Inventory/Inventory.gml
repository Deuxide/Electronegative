// =====================================================================
// Inventory: 4 slots, one item type per slot.
// Picked up items stack in the slot that already holds them, or take the
// first empty slot. A slot's item is used by holding its number key (1-4)
// for INV_HOLD_TIME seconds.
// =====================================================================
#macro INV_SLOTS            4
#macro INV_HOLD_TIME        1        // seconds a slot key must be held to use its item
#macro INV_SYRINGE_HEAL     2        // HP restored by one syringe
#macro DROP_SYRINGE_CHANCE  0.075     // chance an enemy drops a syringe when it dies

// Sets up an empty inventory on a player instance.
// Each slot is undefined or { item, count }.
function inv_init(_p) {
    _p.inv_slots = array_create(INV_SLOTS, undefined);
    _p.inv_hold  = array_create(INV_SLOTS, 0);       // seconds each slot key has been held
    _p.inv_used  = array_create(INV_SLOTS, false);   // true once this hold has used the item
}

// Adds one item. Stacks onto a slot that already holds it, otherwise takes the
// first empty slot. Returns false if there is no room.
function inv_add(_p, _item) {
    for (var i = 0; i < INV_SLOTS; i++) {
        var _s = _p.inv_slots[i];
        if (_s != undefined && _s.item == _item) {
            _s.count++;
            return true;
        }
    }
    for (var i = 0; i < INV_SLOTS; i++) {
        if (_p.inv_slots[i] == undefined) {
            _p.inv_slots[i] = { item: _item, count: 1 };
            return true;
        }
    }
    return false;
}

// Uses one item from a slot. The slot is cleared when its count reaches 0.
function inv_use(_p, _i) {
    var _s = _p.inv_slots[_i];
    if (_s == undefined) return;

    switch (_s.item) {
        case "syringe":
            _p.hp = min(_p.hp + INV_SYRINGE_HEAL, _p.hp_max);
            break;
    }

    _s.count--;
    if (_s.count <= 0) _p.inv_slots[_i] = undefined;
}

// Run each step. Holding a slot's key counts up; at INV_HOLD_TIME the item is
// used once. Releasing the key resets the hold.
function inv_update(_p) {
    var _dt = delta_time / 1000000;

    for (var i = 0; i < INV_SLOTS; i++) {
        if (keyboard_check(ord("1") + i) && _p.inv_slots[i] != undefined) {
            _p.inv_hold[i] += _dt;
            if (!_p.inv_used[i] && _p.inv_hold[i] >= INV_HOLD_TIME) {
                inv_use(_p, i);
                _p.inv_used[i] = true;
            }
        } else {
            _p.inv_hold[i] = 0;
            _p.inv_used[i] = false;
        }
    }
}

// Sprite shown for an item in the HUD and on the ground.
function inv_item_sprite(_item) {
    switch (_item) {
        case "syringe": return s_Syringe_Hp;
    }
    return s_Syringe_Hp;
}
