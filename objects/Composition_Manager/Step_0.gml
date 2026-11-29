if _a == 0 { 
	composition_add(composition, "C", "gas");
	composition_add(composition, "H", "gas");
	composition_add(composition, "H", "gas");
	composition_add(composition, "H", "gas");
	composition_add(composition, "H", "gas");
	composition_add(composition, "H", "gas");
	composition_add(composition, "O", "gas");
	composition_add(composition, "C", "gas");
	composition_add(composition, "Br", "gas")
	composition_add(composition, "Cl", "gas")
	composition_add(composition, "P", "gas")
	_a = 1
}


if _a == 1 {
	composition_evaluate(composition);
	_a = 102013801
}