// Visual representation of the FrSky R-XSR 2.4 GHz micro RC receiver.
// Module body 16 x 11 x 5.4 mm, 1.5 g, with dual IPEX MHF3 diversity whip antennas
// routed in a 90 deg V-angle out the rear (+Y).
// Centred on XY with Z = 0 at the module underside.

module rc_receiver() {
    length = 16.0;
    width = 11.0;
    height = 5.4;

    // Main 16 x 11 x 5.4 mm receiver body with rounded corners.
    hull()
        for (x = [-(length / 2 - 1.0), length / 2 - 1.0],
             y = [-(width / 2 - 1.0), width / 2 - 1.0])
            translate([x, y, 0]) cylinder(h = height, r = 1.0, $fn = 12);

    // Front 5-pin SBUS / S.Port connector header (-Y edge).
    translate([-3.5, -(width / 2 + 1.4), 1.0])
        cube([7.0, 2.0, 2.4]);

    // Tactile bind / F/S button on top face.
    translate([3.5, -1.0, height - 0.1])
        cylinder(h = 0.9, d = 2.2, $fn = 12);

    // Dual IPEX MHF3 connectors and 90 deg V-diversity whip antennas exiting along +Y.
    for (side = [-1, 1]) {
        translate([side * 4.0, width / 2 - 1.5, height - 0.1])
            cylinder(h = 1.2, d = 2.4, $fn = 12);
        path = [
            [side * 4.0,  width / 2 - 0.5, 4.8],
            [side * 7.0,  width / 2 + 8.0, 5.5],
            [side * 16.0, width / 2 + 19.0, 7.0],
            [side * 28.0, width / 2 + 31.0, 9.0],
        ];
        for (i = [0 : len(path) - 2])
            hull()
                for (end = [i, i + 1])
                    translate(path[end]) sphere(d = 1.6, $fn = 10);
        // Active antenna end-cap sleeve (31 mm quarter-wave tip indicator).
        hull() {
            translate(path[2]) sphere(d = 2.1, $fn = 10);
            translate(path[3]) sphere(d = 2.1, $fn = 10);
        }
    }
}
