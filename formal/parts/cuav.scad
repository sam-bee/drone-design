// Visual approximations of the CUAV V5 Nano and NEO V2 housings.
// Small surface features are estimated from product photographs.
// Both modules are centred on XY, with their bases at Z=0 and front toward -Y.

module orientation_mark() {
    linear_extrude(height = 0.8)
        polygon([[-1.8, 1], [1.8, 1], [0, -1.5]]);
}

module case_mark(label, size) {
    linear_extrude(height = 0.7)
        text(label, size = size, font = "DejaVu Sans:style=Bold",
             halign = "center", valign = "center", $fn = 12);
}

module flight_controller() {
    difference() {
        union() {
            // The rear output shroud stands proud of the main face.
            hull()
                for (x = [-18, 18], y = [-28, 28])
                    translate([x, y, 0]) cylinder(h = 11, r = 2, $fn = 16);
            hull()
                for (x = [-18, 18], y = [20, 28])
                    translate([x, y, 10]) cylinder(h = 4, r = 2, $fn = 16);
            // Raised bezel frames the front power socket and status window.
            translate([-7.5, -30, 10]) cube([15, 18, 2]);
        }

        // Socket mouths with representative lengths and a common recessed floor.
        for (socket = [
            [-13, 10, 7], [0, 10, 9], [13, 10, 8],
            [-13, 2, 9], [0, 2, 7], [13, 2, 9],
            [-12, -6, 13], [4, -6, 7], [13, -6, 7],
            [-13, -21, 7], [0, -21, 11], [13, -21, 7]
        ])
            translate([socket[0] - socket[2] / 2, socket[1] - 2, 8.5])
                cube([socket[2], 4, 4]);

        translate([-17, 20, 10.5]) cube([34, 7.5, 4]);

        for (x = [-12, 12])
            translate([x, 15, 10.3]) cylinder(h = 0.8, d = 2, $fn = 16);
        translate([0, -27, 11.4]) orientation_mark();
        translate([0, 15, 10.4]) case_mark("V5 nano", 2.5);

        // The RGB status window and the two screw heads on the front face.
        translate([-5, -15, 11.2]) cube([10, 2.5, 0.9]);
        for (x = [-13, 13])
            translate([x, -14, 10.3]) cylinder(h = 0.8, d = 2.5, $fn = 16);

        // USB and debug ports shown along the left side of the housing.
        translate([-21, 7, 5]) cube([3, 8, 3]);
        translate([-21, -5, 4]) cube([3, 7, 4]);
    }
    for (x = [-15 : 2.5 : 15], y = [21.5, 23.75, 26])
        translate([x - 0.4, y - 0.4, 10.4]) cube([0.8, 0.8, 2.6]);
}

module navigation_puck() {
    difference() {
        // Turn the shell profile to give the lid and lower lip their rounded edges.
        rotate_extrude($fn = 72)
            polygon([[0, 0], [27, 0], [29.2, 1.4], [30, 3], [30, 12.2],
                     [29.5, 13.7], [28.2, 15], [26, 16], [0, 16]]);

        // Shallow circumferential seam in the housing.
        translate([0, 0, 6.5])
            difference() {
                cylinder(h = 0.5, d = 61, $fn = 72);
                cylinder(h = 0.5, d = 59, $fn = 72);
            }
        // The two GPS indicator windows angle towards the centre.
        for (side = [-1, 1])
            translate([side * 17, 10, 15.3])
                rotate([0, 0, side * 25])
                    translate([-4, -1.2, 0]) cube([8, 2.4, 0.8]);

        // A narrow recessed outline leaves the elongated safety button attached.
        translate([0, -18, 15.2])
            difference() {
                hull() {
                    translate([0, -2.5, 0]) cylinder(h = 0.9, d = 3.2, $fn = 24);
                    translate([0, 2.5, 0]) cylinder(h = 0.9, d = 3.2, $fn = 24);
                }
                hull() {
                    translate([0, -2.5, 0]) cylinder(h = 0.9, d = 2.2, $fn = 24);
                    translate([0, 2.5, 0]) cylinder(h = 0.9, d = 2.2, $fn = 24);
                }
            }
        translate([0, -26, 15.3]) orientation_mark();
        translate([0, -3, 15.4]) case_mark("NEO V2", 4.4);
    }
}
