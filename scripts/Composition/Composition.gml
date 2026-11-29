#macro BOND_EN_WEIGHT 200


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
        var _used = 0;

        for (var j = 0; j < array_length(_composition.bonds); j++) {
            var _bond = _composition.bonds[j];

            if (_bond.a == _node.id || _bond.b == _node.id) {
                _used += _bond.order;
            }
        }

        var _free = _node.valence - _used;

        if (_free < 1) {
            show_debug_message("[find_attachment] skip id=" + string(_node.id)
                + " (" + string(_node.symbol) + "), no free bonds");
            continue;
        }

        var _en_diff = abs(_node.electronegativity - _new_electronegativity);

        // Largest deltaEN dominates (x100), then free valence, then recency.
        var _score = (_en_diff * 100) + _free + (_node.id * 0.01);

        show_debug_message("[find_attachment] candidate id=" + string(_node.id)
            + " (" + string(_node.symbol) + "), free=" + string(_free)
            + ", deltaEN=" + string(_en_diff)
            + ", score=" + string(_score));

        if (_score > _best_score) {
            _best_score = _score;
            _best_id = _node.id;
        }
    }

    if (is_undefined(_best_id)) {
        show_debug_message("[find_attachment] FAIL no attachment available");
    } else {
        show_debug_message("[find_attachment] SELECTED id=" + string(_best_id)
            + " with score=" + string(_best_score));
    }

    return _best_id;
}


function composition_roll_bond(_en_diff) {
    var _chance = clamp(_en_diff * BOND_EN_WEIGHT, 0, 100);
    var _roll = random(100);
    var _success = (_roll < _chance);

    show_debug_message("[bond_roll] deltaEN=" + string(_en_diff)
        + ", chance=" + string(_chance) + "%"
        + ", roll=" + string(_roll)
        + " -> " + (_success ? "SUCCESS" : "FAIL"));

    return _success;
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

    var _used_a = 0;
    var _used_b = 0;

    for (var i = 0; i < array_length(_composition.bonds); i++) {
        var _bond = _composition.bonds[i];

        if (_bond.a == _a || _bond.b == _a)
            _used_a += _bond.order;

        if (_bond.a == _b || _bond.b == _b)
            _used_b += _bond.order;
    }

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


function composition_add(_composition, _name, _state) {
    show_debug_message("---------- [add] START name=" + string(_name) + ", state=" + string(_state) + " ----------");

    var _element = element_find(_name, _state);

    if (is_undefined(_element)) {
        show_debug_message("[add] FAIL element not found");
        return false;
    }

    var _attachment = undefined;

    if (array_length(_composition.nodes) > 0) {
        _attachment = composition_find_attachment(
            _composition,
            _element[2],   // valence
            _element[3]    // electronegativity
        );

        if (is_undefined(_attachment)) {
            show_debug_message("[add] FAIL cannot attach '" + string(_name) + "'");
            return false;
        }

        // Roll the bond chance using the deltaEN to the chosen attachment node.
        var _target = composition_get_node(_composition, _attachment);
        var _en_diff = abs(_target.electronegativity - _element[3]);

        if (!composition_roll_bond(_en_diff)) {
            show_debug_message("[add] FAIL bond roll failed, '" + string(_name)
                + "' did not join the composition");
            return false;
        }
    } else {
        show_debug_message("[add] first node, no attachment or roll needed");
    }

    var _id = _composition.next_id;

    var _node = {
        id: _id,
        symbol: _element[0],
        name: _element[1],
        state: _state,
        valence: _element[2],
        electronegativity: _element[3],
        rarity: _element[4],
        traits: _element[5]
    };

    array_push(_composition.nodes, _node);
    _composition.next_id++;

    show_debug_message("[add] node pushed: id=" + string(_id)
        + ", symbol=" + string(_node.symbol)
        + ", valence=" + string(_node.valence)
        + ", EN=" + string(_node.electronegativity)
        + ", rarity=" + string(_node.rarity));

    if (!is_undefined(_attachment)) {
        if (!composition_create_bond(
            _composition,
            _attachment,
            _id,
            1
        )) {
            array_pop(_composition.nodes);
            _composition.next_id--;
            show_debug_message("[add] FAIL bond failed, rolled back node id=" + string(_id));
            return false;
        }
    }

    show_debug_message("[add] SUCCESS '" + string(_node.symbol) + "', total nodes="
        + string(array_length(_composition.nodes))
        + ", total bonds=" + string(array_length(_composition.bonds)));

    return true;
}