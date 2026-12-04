// Tattu 4S 1800 mAh 75C (202 g) soft-case LiPo pack with XT60 lead and dual straps.
// Envelope: 106 x 36 x 25 mm, long axis along Y, Z = 0 at the pack underside.
// Twin Velcro straps wrap up through the continuous flat hexagonal undercarriage.

module pack_section(width, length, height, corner) {
    translate([0, 0, height / 2])
        rotate([90, 0, 0])
            linear_extrude(height = length, center = true)
                offset(r = corner, $fn = 24)
                    square([width - 2 * corner, height - 2 * corner], center = true);
}

module battery_pack() {
    pack_w = 36.0;
    pack_l = 106.0;
    pack_h = 25.0;

    // Main 36 x 106 x 25 mm Tattu 4S 1800 mAh 75C soft-case cell brick.
    pack_section(pack_w, pack_l, pack_h, 3.0);

    // Heat-shrink folded end cuffs at both ends.
    for (y = [-47.5, 47.5])
        translate([0, y, -0.35]) pack_section(pack_w + 0.8, 5.0, pack_h + 0.7, 3.35);

    // Twin Velcro retaining straps (at Y = +/-22 mm) wrapping around the pack and up
    // through the monocoque belly floor (Z = 26..31.4 in local pack coordinates).
    for (y = [-22.0, 22.0]) {
        translate([0, y, -0.8]) pack_section(pack_w + 2.4, 10.0, pack_h + 7.2, 3.6);
        translate([0, y, pack_h + 5.8]) cube([16.0, 10.0, 1.4], center = true);
    }

    // Twin 12 AWG silicone power leads exiting the rear (+Y) end into a keyed XT60 plug.
    for (offset_x = [-3.2, 3.2]) {
        path = [
            [offset_x, 51.5, 14.5],
            [offset_x * 1.15, 60.5, 17.0],
            [offset_x * 1.15, 63.0, 22.5],
        ];
        for (i = [0 : len(path) - 2])
            hull()
                for (end = [i, i + 1])
                    translate(path[end]) sphere(d = 3.4, $fn = 12);
    }

    // Keyed XT60 connector housing at the rear (+Y) of the pack, clear of the hex rear edge.
    translate([0, 63.0, 22.0])
        difference() {
            linear_extrude(height = 11.0)
                polygon([
                    [-8.0, -4.1], [8.0, -4.1], [8.0, 2.0], [5.8, 4.1],
                    [-5.8, 4.1], [-8.0, 2.0]
                ]);
            for (x = [-3.6, 3.6])
                translate([x, 0, 8.2]) cylinder(h = 3.0, d = 3.5, $fn = 16);
        }
}
