$fn = 64;

assert(base_diameter_mm > shaft_diameter_mm && shaft_diameter_mm > 0,
       "Mount diameter must exceed the positive shaft diameter.");
assert(base_height_mm > 0 && shaft_height_mm > 0, "Mount heights must be positive.");

// Two coaxial cylinders make the seat an actual shoulder on the mount.
union() {
    cylinder(d = base_diameter_mm, h = base_height_mm);
    cylinder(d = shaft_diameter_mm, h = base_height_mm + shaft_height_mm);
}
