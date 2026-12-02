// Illustrative wrapped pack. X runs along its length and Z=0 is the pack base.
module pack_section(length, width, height, corner) {
    translate([0, 0, height / 2])
        rotate([90, 0, 90])
            linear_extrude(height = length, center = true)
                offset(r = corner, $fn = 24)
                    square([width - 2 * corner, height - 2 * corner], center = true);
}

module battery_pack() {
    pack_section(62, 26, 20, 3);

    // Folded wrap at each end, and a wider strap with a folded-back tab.
    for (x = [-27.5, 27.5])
        translate([x, 0, -0.35]) pack_section(3, 26.7, 20.7, 3.35);
    // The centre band passes underneath the tray as well as over the pack.
    translate([0, 0, -3.8]) pack_section(10, 28, 24.8, 4);
    difference() {
        translate([-4.5, -8.5, 20.8]) cube([9, 15, 1.2]);
        for (y = [-6 : 2.5 : 4])
            translate([-3.5, y, 21.6]) cube([7, 0.8, 0.6]);
    }

    // A short pair of leads and a keyed plug show the end of the pack.
    for (offset_y = [-1.8, 1.8]) {
        path = [[30, -3 + offset_y, 10], [36, -4 + offset_y, 10],
                [41 - offset_y, -1, 9], [42 - offset_y, 5, 7],
                [42 - offset_y, 8.5, 7]];
        for (i = [0 : len(path) - 2])
            hull()
                for (end = [i, i + 1])
                    translate(path[end]) sphere(d = 2.3, $fn = 12);
    }
    translate([42, 17, 7])
        rotate([90, 0, 0])
            difference() {
                linear_extrude(height = 9)
                    polygon([[-4.8, -3], [4.8, -3], [4.8, 1.4], [3.2, 3],
                             [-3.2, 3], [-4.8, 1.4]]);
                for (x = [-2.2, 2.2])
                    translate([x, 0, -0.1]) cylinder(h = 2.6, d = 2.5, $fn = 16);
            }
}
