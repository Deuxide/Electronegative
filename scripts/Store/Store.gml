function store(){

#region Gaseous Elements

global.gaseous_elements = [
    // Symbol. name, valence, electronegativity, rarity, traits
	// rarity scale from 1 to 10 ( not linear ), 10 being as the rarest
	// traits/stats on a scale from 1 to 20, negative also works as the anti thing idk yea let's go
	// TRAITS ARE STACKABLE LET'S GOOO
    ["H", "Hydrogen", 1, 2.1, 2, [
        ["Flammable", 4],
        ["Acidic", 8],
		["Corrosive", 1]
    ]],

    ["C", "Carbon", 4, 2.5, 1, [  // the backbone of the composition
	]],

    ["O", "Oxygen", 2, 3.5, 3, [
        ["Flammable", 2],
        ["Corrosive", 2]
    ]],

    ["P", "Phosphor", 2, 2.1, 4, [
        ["Fluorescence", 15]
    ]],

    ["Cl", "Chlorine", 1, 3.0, 4, [
        ["Disinfectant", 7]
    ]],

    ["Br", "Bromine", 1, 2.8, 6, [
        ["Flammable", -3],
        ["Corrosive", 4]
    ]]
];


#endregion

#region Solid Elements

global.solid_elements = [

    ["Li", "Lithium", 1, 0.2, [
        ["Reactive", 10]
    ]],

];

#endregion

#region Traits

global.trait_definitions = {
	
    Flammable: {
        apply: function(_value, _stats) {

        }
    },

    Acidic: {
        apply: function(_value, _stats) {

        }
    },

    Corrosive: {
        apply: function(_value, _stats) {

        }
    }
	
};



#endregion

}