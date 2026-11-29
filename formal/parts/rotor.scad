$fn = 64;

assert(span_mm > hub_diameter_mm && hub_diameter_mm > bore_diameter_mm && bore_diameter_mm > 0,
       "Rotor span, hub diameter and bore diameter must decrease and be positive.");
assert(chord_mm > 0 && thickness_mm > 0, "Blade chord and thickness must be positive.");

module blade() {
    tip = span_mm / 2;
    root = hub_diameter_mm / 4;
    polygon([
        [root,       -0.25 * chord_mm],
        [0.62 * tip, -0.36 * chord_mm],
        [0.90 * tip, -0.13 * chord_mm],
        [tip,         0],
        [0.92 * tip,  0.25 * chord_mm],
        [0.60 * tip,  0.64 * chord_mm],
        [root,        0.5 * chord_mm]
    ]);
}

// A flat silhouette for observing a shaft rotation.
linear_extrude(height = thickness_mm)
    difference() {
        union() {
            circle(d = hub_diameter_mm);
            blade();
            rotate(180) blade();
        }
        circle(d = bore_diameter_mm);
    }
