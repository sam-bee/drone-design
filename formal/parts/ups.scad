// Taped-together 5 V UPS sub-assembly (treated as a single component, 50.2 g total):
//   - Tattu 3S 450 mAh 75C LiPo (Standard 3DXR variant): 45.0 x 24.0 x 21.0 mm, 42.0 g
//   - Pololu D24V90F5 5 V 9 A step-down regulator:       40.6 x 20.3 x 7.6 mm,   4.8 g
//   - Pololu 5398 Power ORing Ideal Diode Pair (4-60 V): 19.0 x 19.7 x 2.8 mm,   1.4 g
//   - Tape wraps & short XT30 interconnect leads:                               ~2.0 g
// Local frame: long axis (45 mm) along X, stacked width (34.4 mm bare / 35.2 mm taped) along Y,
// Z = 0 at underside of the taped bundle (21.8 mm tall).

module ups_pack_section(length, width, height, corner) {
    translate([0, 0, height / 2])
        rotate([0, 90, 0])
            linear_extrude(height = length, center = true)
                offset(r = corner, $fn = 20)
                    square([height - 2 * corner, width - 2 * corner], center = true);
}

module ups_module() {
    tape_t = 0.4;
    bat_l = 45.0;
    bat_w = 24.0;
    bat_h = 21.0;

    // Stack along Y centred symmetrically about Y = 0 (bare span Y = -17.2..+17.2 mm):
    //   Pololu D24V90F5 (-Y, 7.6 mm) | Tattu 3S 450 mAh (24.0 mm) | Pololu 5398 (+Y, 2.8 mm)
    bat_y = 2.4;                 // LiPo spans Y = -9.6..+14.4 mm
    reg_front_y = -17.2;         // D24V90F5 spans Y = -17.2..-9.6 mm (PCB flush at Y = -9.6)
    oring_rear_y = 17.2;         // Pololu 5398 spans Y = +14.4..+17.2 mm (PCB flush at Y = +14.4)

    // 1. Tattu 3S 450 mAh 75C LiPo cell brick (45 x 24 x 21 mm) with folded end cuffs.
    translate([0, bat_y, tape_t]) {
        ups_pack_section(bat_l, bat_w, bat_h, 2.0);
        for (x = [-19.5, 19.5])
            translate([x, 0, -0.2]) ups_pack_section(3.6, bat_w + 0.5, bat_h + 0.4, 2.2);
    }

    // Short XT30 discharge plug stub tucked cleanly against the +X end of the backup LiPo.
    translate([bat_l / 2 - 0.5, bat_y, tape_t + 10.5]) {
        for (dz = [-2.2, 2.2])
            hull() {
                translate([0, 0, dz]) sphere(d = 2.4, $fn = 10);
                translate([3.0, 0, dz]) sphere(d = 2.4, $fn = 10);
            }
        translate([3.5, 0, 0])
            cube([4.0, 10.2, 5.4], center = true);
    }

    // 2. Pololu D24V90F5 5 V buck regulator (40.6 x 20.3 x 7.6 mm) taped flat to the -Y face.
    // PCB (1.6 mm thick) overlaps LiPo by 0.3 mm for clean manifold union; inductor & caps project to Y = -17.2.
    translate([0, bat_y - bat_w / 2, tape_t + bat_h / 2]) {
        translate([-20.3, -1.6, -10.15])
            cube([40.6, 1.9, 20.3]);
        // Shielded power inductor (10 x 10 x 6.0 mm) and adjacent filter capacitors / IC block.
        translate([-5.5, -7.6, -5.0])
            cube([10.0, 6.2, 10.0]);
        translate([-16.0, -5.8, -6.5])
            cube([9.0, 4.4, 13.0]);
        translate([6.0, -5.6, -6.0])
            cube([11.0, 4.2, 12.0]);
    }

    // 3. Pololu 5398 Power ORing Ideal Diode Pair (19.0 x 19.7 x 2.8 mm) taped flat to the +Y face.
    // PCB (1.6 mm thick) overlaps LiPo by 0.3 mm; dual ideal-diode MOSFETs project to Y = +17.2.
    translate([0, bat_y + bat_w / 2, tape_t + bat_h / 2]) {
        translate([-9.5, -0.3, -9.85])
            cube([19.0, 1.9, 19.7]);
        for (z_off = [-4.2, 4.2])
            translate([-5.5, 1.4, z_off - 2.6])
                cube([11.0, 1.4, 5.2]);
    }

    // 4. Twin Kapton/electrical tape bands wrapping the three components into one bundle.
    for (x = [-11.5, 11.5])
        translate([x, 0, 0])
            ups_pack_section(6.0, (oring_rear_y - reg_front_y) + 2 * tape_t, bat_h + 2 * tape_t, 2.2);
}
