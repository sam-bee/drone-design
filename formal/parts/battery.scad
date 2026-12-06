// Tattu 4S 1800 mAh 75C (202 g) soft-case LiPo pack with rear XT60 lead and Velcro cable tie.
// Envelope: 106 x 36 x 25 mm, long axis along Y, Z = 0 at the pack underside.
// Sized to slide fore-aft into the dedicated lower internal battery enclosure from the rear (+Y),
// retained by a 10 mm Velcro cable tie threaded through slots in the laterally adjacent rear pillars.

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

    // 10 mm wide x 1.6 mm thick Velcro cable tie threaded laterally through the rear corner pillar slots
    // above the rear arm roots (local Z = 14.2..24.2 mm / world Z = 36.2..46.2 mm), pressing snugly against
    // the rear battery face (Y = 53.0 mm) and wrapping around both adjacent pillars above the XT60 plug.
    strap_w = 10.0;
    strap_t = 1.6;
    strap_z = 19.2;
    strap_pts = [
        [-37.4, 53.75],
        [ 37.4, 53.75],
        [ 34.2, 59.60],
        [-34.2, 59.60],
    ];
    translate([0, 0, strap_z])
        linear_extrude(height = strap_w, center = true)
            for (i = [0 : len(strap_pts) - 1])
                hull() {
                    translate(strap_pts[i]) circle(d = strap_t, $fn = 12);
                    translate(strap_pts[(i + 1) % len(strap_pts)]) circle(d = strap_t, $fn = 12);
                }
    // Velcro cable-tie cinch eye buckle and overlapped hook-and-loop fastening tail on the rear return pass.
    translate([-11.0, 59.8, strap_z])
        cube([3.2, 3.0, strap_w + 1.2], center = true);
    translate([6.0, 60.5, strap_z])
        cube([20.0, 1.4, strap_w], center = true);

    // Twin 12 AWG silicone power leads exiting the lower rear (+Y) edge cleanly below the Velcro retaining strap
    // into a keyed XT60 plug (world Z = 24.0..34.0 mm, clear of both the Velcro strap above and the Z = 18 mm belly).
    for (offset_x = [-3.2, 3.2]) {
        path = [
            [offset_x, 51.5, 6.0],
            [offset_x * 1.15, 60.0, 6.0],
            [offset_x * 1.15, 63.5, 6.5],
        ];
        for (i = [0 : len(path) - 2])
            hull()
                for (end = [i, i + 1])
                    translate(path[end]) sphere(d = 3.4, $fn = 12);
    }

    // Keyed XT60 connector housing just outside the rear (+Y) battery bay mouth below the Velcro strap.
    translate([0, 63.5, 2.0])
        difference() {
            linear_extrude(height = 10.0)
                polygon([
                    [-8.0, -4.1], [8.0, -4.1], [8.0, 2.0], [5.8, 4.1],
                    [-5.8, 4.1], [-8.0, 2.0]
                ]);
            for (x = [-3.6, 3.6])
                translate([x, 0, 7.2]) cylinder(h = 3.0, d = 3.5, $fn = 16);
        }
}
