assert(length_mm > 0 && diameter_mm > 0, "Shaft dimensions must be positive.");
cylinder(h = length_mm, d = diameter_mm, $fn = 64);
