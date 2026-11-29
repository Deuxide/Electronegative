if _a == 0 { 
	composition_add(composition, "C", "gas");
	composition_add(composition, "H", "gas");
	composition_add(composition, "H", "gas");
	composition_add(composition, "H", "gas");
	composition_add(composition, "H", "gas");
	composition_add(composition, "H", "gas");
	_a = 1
}


if _a == 1 {
	composition_evaluate(composition);
	_a = 102013801
}