function store(){

#region Gaseous Elements

global.gaseous_elements = [
    // Symbol, name, valence, electronegativity, rarity, traits, CPK color
    // rarity scale from 1 to 10 (not linear), 10 being the rarest
    // traits/stats on a scale from 1 to 20, negative also works
    // TRAITS ARE STACKABLE LET'S GOOO

	["H", "Hydrogen", 1, 2.1, 2, [
	    ["Flammable", 4],
	    ["Acidic", 8],
	    ["Corrosive", 1]
	], #FFFFFF, 0.80 ],

	["C", "Carbon", 4, 2.5, 1, [
	    ["Flammable", -2],
		["Reactive", 3]
	], #909090, 1.30 ],

	["N", "Nitrogen", 3, 3.0, 2, [
	    ["Reactive", -4],
		["Flammable", -2],
		["Disinfectant", 5]
	], #3050F8, 1.13 ],

	["O", "Oxygen", 2, 3.5, 3, [
	    ["Flammable", 2],
	    ["Corrosive", 2]
	], #FF0D0D, 1.12 ],

	["F", "Fluorine", 1, 4.0, 8, [
	    ["Reactive", 14],
	    ["Corrosive", 5]
	], #90E050, 1.07 ],

	["P", "Phosphorus", 3, 2.1, 5, [
		["Reactive", 2],
	    ["Fluorescence", 15]
	], #FF8000, 1.39 ],

	["S", "Sulfur", 2, 2.5, 5, [
	    ["Flammable", 2],
	    ["Toxic", 4]
	], #FFFF30, 1.39 ],

	["Cl", "Chlorine", 1, 3.0, 4, [
	    ["Disinfectant", 8]
	], #00FF00, 1.34 ],

	["Br", "Bromine", 1, 2.8, 7, [
	    ["Flammable", -3],
	    ["Corrosive", 5]
	], #B22222, 1.44 ]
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