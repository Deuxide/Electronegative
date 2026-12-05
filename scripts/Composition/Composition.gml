#macro BOND_EN_WEIGHT 150


function element_find(_name, _state) {
    show_debug_message("[element_find] START name=" + string(_name) + ", state=" + string(_state));

    var _database;

    switch (_state) {
        case "gas":
            _database = global.gaseous_elements;
            break;

        case "solid":
            _database = global.solid_elements;
            break;

        case "liquid":
            _database = global.liquid_elements;
            break;

        default:
            show_debug_message("[element_find] FAIL unknown state: " + string(_state));
            return undefined;
    }

    show_debug_message("[element_find] searching " + string(array_length(_database)) + " elements");

    for (var i = 0; i < array_length(_database); i++) {
        if (_database[i][0] == _name || _database[i][1] == _name) {
            show_debug_message("[element_find] FOUND at index " + string(i) + ": " + string(_database[i][0]));
            return _database[i];
        }
    }

    show_debug_message("[element_find] FAIL '" + string(_name) + "' not found in state '" + string(_state) + "'");
    return undefined;
}


function composition_create() {
    show_debug_message("[composition_create] new empty composition");

    return {
        nodes: [],
        bonds: [],
        next_id: 0
    };
}


function composition_get_node(_composition, _id) {
    for (var i = 0; i < array_length(_composition.nodes); i++) {
        if (_composition.nodes[i].id == _id) {
            return _composition.nodes[i];
        }
    }

    return undefined;
}


// Total bond order currently used by a node.
function composition_node_used(_composition, _id) {
    var _used = 0;

    for (var i = 0; i < array_length(_composition.bonds); i++) {
        var _bond = _composition.bonds[i];

        if (_bond.a == _id || _bond.b == _id) {
            _used += _bond.order;
        }
    }

    return _used;
}


// Number of bonds touching a node (how many neighbours it has).
function composition_degree(_composition, _id) {
    var _degree = 0;

    for (var i = 0; i < array_length(_composition.bonds); i++) {
        var _bond = _composition.bonds[i];

        if (_bond.a == _id || _bond.b == _id) {
            _degree++;
        }
    }

    return _degree;
}


// Builds a node struct from an element database entry.
function composition_make_node(_id, _element, _state) {
    return {
        id: _id,
        symbol: _element[0],
        name: _element[1],
        state: _state,
        valence: _element[2],
        electronegativity: _element[3],
        rarity: _element[4],
        traits: _element[5]
    };
}


// Used only when the composition has at least one free slot.
// The bond is guaranteed here, so deltaEN is not used.
// Picks the node with the highest total valence that still has a free slot.
// Ties go to the most recent node.
function composition_find_attachment(_composition, _new_valence, _new_electronegativity) {
    show_debug_message("[find_attachment] START new_valence=" + string(_new_valence)
        + ", new_EN=" + string(_new_electronegativity)
        + ", nodes=" + string(array_length(_composition.nodes))
        + ", bonds=" + string(array_length(_composition.bonds)));

    if (_new_valence < 1) {
        show_debug_message("[find_attachment] FAIL new element has no valence to bond with");
        return undefined;
    }

    var _best_id = undefined;
    var _best_score = -infinity;

    for (var i = 0; i < array_length(_composition.nodes); i++) {
        var _node = _composition.nodes[i];
        var _free = _node.valence - composition_node_used(_composition, _node.id);

        if (_free < 1) {
            show_debug_message("[find_attachment] skip id=" + string(_node.id)
                + " (" + string(_node.symbol) + "), no free bonds");
            continue;
        }

        // Highest total valence wins (carbon = 4). Recency breaks ties.
        var _score = (_node.valence * 100) + (_node.id * 0.01);

        show_debug_message("[find_attachment] candidate id=" + string(_node.id)
            + " (" + string(_node.symbol) + "), free=" + string(_free)
            + ", score=" + string(_score));

        if (_score > _best_score) {
            _best_score = _score;
            _best_id = _node.id;
        }
    }

    if (is_undefined(_best_id)) {
        show_debug_message("[find_attachment] FAIL no free slot in composition");
    } else {
        show_debug_message("[find_attachment] SELECTED id=" + string(_best_id)
            + " with score=" + string(_best_score));
    }

    return _best_id;
}


function composition_create_bond(_composition, _a, _b, _order) {
    show_debug_message("[create_bond] START a=" + string(_a) + ", b=" + string(_b) + ", order=" + string(_order));

    if (_a == _b) {
        show_debug_message("[create_bond] FAIL cannot bond a node to itself");
        return false;
    }

    var _node_a;
    var _node_b;

    var _found_a = false;
    var _found_b = false;

    for (var i = 0; i < array_length(_composition.nodes); i++) {
        var _node = _composition.nodes[i];

        if (_node.id == _a) {
            _node_a = _node;
            _found_a = true;
        }

        if (_node.id == _b) {
            _node_b = _node;
            _found_b = true;
        }
    }

    if (!_found_a || !_found_b) {
        show_debug_message("[create_bond] FAIL node missing: found_a=" + string(_found_a)
            + ", found_b=" + string(_found_b) + " (1=yes, 0=no)");
        return false;
    }

    var _used_a = composition_node_used(_composition, _a);
    var _used_b = composition_node_used(_composition, _b);

    show_debug_message("[create_bond] A " + string(_node_a.symbol) + ": used=" + string(_used_a) + "/" + string(_node_a.valence));
    show_debug_message("[create_bond] B " + string(_node_b.symbol) + ": used=" + string(_used_b) + "/" + string(_node_b.valence));

    if (_used_a + _order > _node_a.valence) {
        show_debug_message("[create_bond] FAIL valence exceeded on A (id=" + string(_a) + ")");
        return false;
    }

    if (_used_b + _order > _node_b.valence) {
        show_debug_message("[create_bond] FAIL valence exceeded on B (id=" + string(_b) + ")");
        return false;
    }

    var _difference = abs(
        _node_a.electronegativity -
        _node_b.electronegativity
    );

    array_push(_composition.bonds, {
        a: _a,
        b: _b,
        order: _order,
        electronegativity_difference: _difference
    });

    show_debug_message("[create_bond] SUCCESS " + string(_node_a.symbol) + " <-> " + string(_node_b.symbol)
        + ", order=" + string(_order)
        + ", EN difference=" + string(_difference)
        + ", total bonds=" + string(array_length(_composition.bonds)));

    return true;
}


// ---------------------------------------------------------------------
// Hub replacement
// Used only when no node has a free slot.
//   1. Hub valence = highest valence among bonded nodes (carbon with 4 in CH4).
//   2. Candidate bonds = bonds that touch a hub. Pick the lowest deltaEN.
//   3. Ties: prefer a terminal leaf (no chain beyond it), then random.
// Returns { bond_index, hub_id, leaf_id, d_bond } or undefined.
// ---------------------------------------------------------------------
function composition_find_replacement(_composition) {
    show_debug_message("[replace] START searching replacement bond");

    var _max_valence = 0;

    for (var i = 0; i < array_length(_composition.nodes); i++) {
        var _node = _composition.nodes[i];

        if (composition_degree(_composition, _node.id) > 0 && _node.valence > _max_valence) {
            _max_valence = _node.valence;
        }
    }

    if (_max_valence == 0) {
        show_debug_message("[replace] FAIL no bonded nodes to replace");
        return undefined;
    }

    var _options = [];
    var _min_delta = infinity;

    for (var j = 0; j < array_length(_composition.bonds); j++) {
        var _bond = _composition.bonds[j];
        var _na = composition_get_node(_composition, _bond.a);
        var _nb = composition_get_node(_composition, _bond.b);

        // A bond can be replaced from either side if both ends are max-valence.
        var _pairs = [];

        if (_na.valence == _max_valence) {
            array_push(_pairs, { hub: _na, leaf: _nb });
        }

        if (_nb.valence == _max_valence) {
            array_push(_pairs, { hub: _nb, leaf: _na });
        }

        for (var k = 0; k < array_length(_pairs); k++) {
            var _pair = _pairs[k];

            array_push(_options, {
                bond_index: j,
                hub_id: _pair.hub.id,
                leaf_id: _pair.leaf.id,
                leaf_terminal: (composition_degree(_composition, _pair.leaf.id) == 1),
                d_bond: _bond.electronegativity_difference
            });

            _min_delta = min(_min_delta, _bond.electronegativity_difference);
        }
    }

    if (array_length(_options) == 0) {
        show_debug_message("[replace] FAIL no bond touches a max-valence hub");
        return undefined;
    }

    // Keep only the options tied on the lowest deltaEN.
    var _tied = [];

    for (var m = 0; m < array_length(_options); m++) {
        if (abs(_options[m].d_bond - _min_delta) < 0.0001) {
            array_push(_tied, _options[m]);
        }
    }

    // Prefer terminal leaves (avoids cutting a chain in the middle).
    var _terminal = [];

    for (var t = 0; t < array_length(_tied); t++) {
        if (_tied[t].leaf_terminal) {
            array_push(_terminal, _tied[t]);
        }
    }

    var _pool = (array_length(_terminal) > 0) ? _terminal : _tied;
    var _pick = _pool[irandom(array_length(_pool) - 1)];

    show_debug_message("[replace] PICKED hub=" + string(_pick.hub_id)
        + ", leaf=" + string(_pick.leaf_id)
        + ", d_bond=" + string(_pick.d_bond)
        + ", candidates=" + string(array_length(_options))
        + ", tied=" + string(array_length(_tied))
        + ", terminal=" + string(array_length(_terminal)));

    return _pick;
}


// Returns the leaf plus everything reachable from it without passing the hub.
// For a terminal leaf this is just the leaf.
function composition_collect_branch(_composition, _leaf_id, _hub_id) {
    var _set = [_leaf_id];
    var _queue = [_leaf_id];

    while (array_length(_queue) > 0) {
        var _current = array_shift(_queue);

        for (var i = 0; i < array_length(_composition.bonds); i++) {
            var _bond = _composition.bonds[i];
            var _other = undefined;

            if (_bond.a == _current) {
                _other = _bond.b;
            } else if (_bond.b == _current) {
                _other = _bond.a;
            }

            if (is_undefined(_other)) continue;
            if (_other == _hub_id) continue;
            if (array_contains(_set, _other)) continue;

            array_push(_set, _other);
            array_push(_queue, _other);
        }
    }

    return _set;
}


// Removes the branch and bonds the new element into the hub's freed slot.
function composition_apply_replacement(_composition, _replacement, _element, _state) {
    var _removed = composition_collect_branch(_composition, _replacement.leaf_id, _replacement.hub_id);

    show_debug_message("[replace] removing ids=" + string(_removed)
        + " (leaf=" + string(_replacement.leaf_id) + ", hub=" + string(_replacement.hub_id) + ")");

    for (var i = array_length(_composition.bonds) - 1; i >= 0; i--) {
        var _bond = _composition.bonds[i];

        if (array_contains(_removed, _bond.a) || array_contains(_removed, _bond.b)) {
            array_delete(_composition.bonds, i, 1);
        }
    }

    for (var i = array_length(_composition.nodes) - 1; i >= 0; i--) {
        if (array_contains(_removed, _composition.nodes[i].id)) {
            array_delete(_composition.nodes, i, 1);
        }
    }

    var _node = composition_make_node(_composition.next_id, _element, _state);
    array_push(_composition.nodes, _node);
    _composition.next_id++;

    if (!composition_create_bond(_composition, _replacement.hub_id, _node.id, 1)) {
        // Should not happen: the removed bond freed the hub's slot.
        show_debug_message("[replace] FAIL could not bond new element to hub");
        return false;
    }

    return true;
}


function composition_formula(_composition) {
    if (array_length(_composition.nodes) == 0) {
        return "(empty)";
    }

    var _counts = {};

    for (var i = 0; i < array_length(_composition.nodes); i++) {
        var _sym = _composition.nodes[i].symbol;

        if (!variable_struct_exists(_counts, _sym)) {
            variable_struct_set(_counts, _sym, 0);
        }

        variable_struct_set(_counts, _sym, variable_struct_get(_counts, _sym) + 1);
    }

    var _keys = variable_struct_get_names(_counts);
    array_sort(_keys, true);

    var _ordered = [];

    if (variable_struct_exists(_counts, "C")) {
        array_push(_ordered, "C");

        if (variable_struct_exists(_counts, "H")) {
            array_push(_ordered, "H");
        }

        for (var i = 0; i < array_length(_keys); i++) {
            if (_keys[i] != "C" && _keys[i] != "H") {
                array_push(_ordered, _keys[i]);
            }
        }
    } else {
        _ordered = _keys;
    }

    var _formula = "";

    for (var i = 0; i < array_length(_ordered); i++) {
        var _sym = _ordered[i];
        var _count = variable_struct_get(_counts, _sym);

        _formula += _sym;

        if (_count > 1) {
            _formula += string(_count);
        }
    }

    return _formula;
}


function composition_evaluate(_composition) {
    show_debug_message("[evaluate] START nodes=" + string(array_length(_composition.nodes)));

    var _result = {};

    for (var i = 0; i < array_length(_composition.nodes); i++) {
        var _node = _composition.nodes[i];

        show_debug_message("[evaluate] node id=" + string(_node.id) + " (" + string(_node.symbol)
            + "), traits=" + string(array_length(_node.traits)));

        for (var j = 0; j < array_length(_node.traits); j++) {
            var _trait = _node.traits[j];

            var _name = _trait[0];
            var _value = _trait[1];

            if (!variable_struct_exists(_result, _name)) {
                variable_struct_set(_result, _name, 0);
            }

            variable_struct_set(
                _result,
                _name,
                variable_struct_get(_result, _name) + _value
            );

            show_debug_message("[evaluate]   " + string(_name) + " += " + string(_value)
                + " -> total=" + string(variable_struct_get(_result, _name)));
        }
    }

    show_debug_message("[evaluate] FORMULA " + composition_formula(_composition));
    show_debug_message("[evaluate] RESULT " + string(_result));

    return _result;
}


// ---------------------------------------------------------------------
// Element addition
// Element fields: [0] symbol, [1] name, [2] valence, [3] EN, [4] rarity, [5] traits
//
// Free slot exists  -> bond 100% to the free-slot node with the largest deltaEN.
// No free slot      -> hub replacement. Chance = |deltaEN_new - deltaEN_bond| * BOND_EN_WEIGHT.
//                      Success replaces the chosen branch, failure leaves the composition unchanged.
// ---------------------------------------------------------------------
function composition_add(_composition, _name, _state) {
    show_debug_message("---------- [add] START name=" + string(_name) + ", state=" + string(_state) + " ----------");

    var _element = element_find(_name, _state);

    if (is_undefined(_element)) {
        show_debug_message("[add] FAIL element not found");
        return false;
    }

    // First element: nothing to bond to.
    if (array_length(_composition.nodes) == 0) {
        show_debug_message("[add] first node, no attachment or roll needed");

        array_push(_composition.nodes, composition_make_node(_composition.next_id, _element, _state));
        _composition.next_id++;

        show_debug_message("[add] SUCCESS '" + string(_element[0]) + "' as first node");
        return true;
    }

    // Free slot available: guaranteed bond.
    var _attachment = composition_find_attachment(_composition, _element[2], _element[3]);

    if (!is_undefined(_attachment)) {
        show_debug_message("[add] free slot found, bonding 100% to id=" + string(_attachment));

        var _node = composition_make_node(_composition.next_id, _element, _state);
        array_push(_composition.nodes, _node);
        _composition.next_id++;

        if (!composition_create_bond(_composition, _attachment, _node.id, 1)) {
            array_pop(_composition.nodes);
            _composition.next_id--;
            show_debug_message("[add] FAIL bond failed, rolled back node id=" + string(_node.id));
            return false;
        }

        show_debug_message("[add] SUCCESS '" + string(_node.symbol) + "', total nodes="
            + string(array_length(_composition.nodes))
            + ", total bonds=" + string(array_length(_composition.bonds)));
        return true;
    }

    // No free slot: hub replacement.
    show_debug_message("[add] no free slot, trying hub replacement");

    if (_element[2] < 1) {
        show_debug_message("[add] FAIL new element has no valence to bond with");
        return false;
    }

    var _replacement = composition_find_replacement(_composition);

    if (is_undefined(_replacement)) {
        show_debug_message("[add] FAIL no replacement bond available");
        return false;
    }

    var _hub = composition_get_node(_composition, _replacement.hub_id);
    var _d_new = abs(_hub.electronegativity - _element[3]);
    var _delta = abs(_d_new - _replacement.d_bond);
    var _chance = clamp(_delta * BOND_EN_WEIGHT, 0, 100);
    var _roll = random(100);
    var _success = (_roll < _chance);

    show_debug_message("[replace] deltaEN_new=" + string(_d_new)
        + ", deltaEN_bond=" + string(_replacement.d_bond)
        + ", delta=" + string(_delta)
        + ", chance=" + string(_chance) + "%"
        + ", roll=" + string(_roll)
        + " -> " + (_success ? "SUCCESS" : "FAIL"));

    if (!_success) {
        show_debug_message("[add] FAIL replacement roll failed, '" + string(_name) + "' did not join");
        return false;
    }

    if (!composition_apply_replacement(_composition, _replacement, _element, _state)) {
        show_debug_message("[add] FAIL replacement could not be applied");
        return false;
    }

    show_debug_message("[add] SUCCESS '" + string(_element[0]) + "' replaced branch, total nodes="
        + string(array_length(_composition.nodes))
        + ", total bonds=" + string(array_length(_composition.bonds)));

    return true;
}
	


#macro PHASE_SOLID_MAX_K  200    // below this: solid
#macro PHASE_GAS_MIN_K    400    // at or above this: gas, in between: liquid

function composition_phase(_temperature_k) {
    if (_temperature_k < PHASE_SOLID_MAX_K) return "solid";
    if (_temperature_k >= PHASE_GAS_MIN_K) return "gas";
    return "liquid";
}



function composition_layout(_composition, _spacing) {
    var _pos = {};

    if (array_length(_composition.nodes) == 0) {
        return _pos;
    }

    var _root = _composition.nodes[0].id;
    var _out = {};   // id -> outward angle (degrees) from its parent

    variable_struct_set(_pos, string(_root), { x: 0, y: 0 });
    variable_struct_set(_out, string(_root), 0);

    var _queue = [_root];

    while (array_length(_queue) > 0) {
        var _id = array_shift(_queue);
        var _p = variable_struct_get(_pos, string(_id));
        var _base = variable_struct_get(_out, string(_id));
        var _is_root = (_id == _root);

        // Neighbours that have not been placed yet
        var _kids = [];

        for (var i = 0; i < array_length(_composition.bonds); i++) {
            var _bond = _composition.bonds[i];
            var _other = undefined;

            if (_bond.a == _id) {
                _other = _bond.b;
            } else if (_bond.b == _id) {
                _other = _bond.a;
            }

            if (is_undefined(_other)) continue;
            if (variable_struct_exists(_pos, string(_other))) continue;

            array_push(_kids, _other);
        }

        var _k = array_length(_kids);

        for (var c = 0; c < _k; c++) {
            var _kid = _kids[c];

            // A ring can reach the same node twice; place it only once
            if (variable_struct_exists(_pos, string(_kid))) continue;

            var _angle;

            if (_is_root) {
                // Root: spread children evenly around the full circle
                _angle = c * 360 / _k;
            } else {
                // Other nodes: fan children out from the outward direction
                _angle = _base + (c - (_k - 1) / 2) * 60;
            }

            variable_struct_set(_pos, string(_kid), {
                x: _p.x + lengthdir_x(_spacing, _angle),
                y: _p.y + lengthdir_y(_spacing, _angle)
            });
            variable_struct_set(_out, string(_kid), _angle);
            array_push(_queue, _kid);
        }
    }

    return _pos;
}