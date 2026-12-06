// Visual representations of the central power distribution & regulation boards:
//   - Matek PDB-HEX (49.0 x 40.0 x 6.0 mm, 12.0 g): 6-ESC power distribution, 264 A current
//     sensor, and 5 V / 5 A BEC supplying the CUAV V5 Nano flight controller.
//     Dual 30.5 x 30.5 mm and 20 x 20 mm M3 mounting patterns; centred on XY, Z = 0 at PCB underside.
//   - Micro 9 V / 3 A VTX BEC (12.0 x 16.0 x 4.5 mm, 2.0 g): dedicated step-down regulator
//     supplying regulated 9 V to the 3-12.6 V Walksnail Ascent Lite VTX on 4S.
//     Centred on XY, Z = 0 at PCB underside.

module pdb_hex() {
    board_x = 49.0;
    board_y = 40.0;
    pcb_t = 1.6;
    corner = 2.5;

    difference() {
        union() {
            // 49 x 40 x 1.6 mm high-current copper PDB.
            hull()
                for (x = [-(board_x / 2 - corner), board_x / 2 - corner],
                     y = [-(board_y / 2 - corner), board_y / 2 - corner])
                    translate([x, y, 0]) cylinder(h = pcb_t, r = corner, $fn = 16);

            // Six pairs of raised ESC battery/ground solder pads along the left/right edges.
            for (side = [-1, 1], y = [-12.0, 0.0, 12.0])
                translate([side * (board_x / 2 - 4.0), y, pcb_t - 0.1])
                    cube([5.0, 6.5, 0.9], center = true);

            // Rear (+Y) high-current battery XT60 solder pads and low-ESR filter capacitor (Z = 1.6..6.0 mm).
            for (x = [-4.5, 4.5])
                translate([x, board_y / 2 - 3.5, pcb_t - 0.1])
                    cube([5.5, 4.5, 1.1], center = true);
            translate([0, 9.5, pcb_t + 2.2 - 0.2])
                rotate([0, 90, 0])
                    cylinder(h = 10.0, d = 4.4, center = true, $fn = 16);

            // Central 264 A current-sense shunt and onboard 5 V / 5 A synchronous buck inductor (to Z = 6.0 mm).
            translate([-5.5, -4.0, pcb_t - 0.2])
                cube([10.0, 10.0, 4.6]);
            translate([5.5, -5.0, pcb_t - 0.2])
                cube([7.0, 8.0, 3.2]);
            // Front (-Y) 6-pin JST/solder power-sense header facing the CUAV V5 Nano.
            translate([0, -(board_y / 2 - 3.0), pcb_t + 1.1])
                cube([11.0, 3.6, 2.6], center = true);
        }

        // Standard 30.5 x 30.5 mm M3 mounting holes (dia 3.2 mm).
        for (x = [-15.25, 15.25], y = [-15.25, 15.25])
            translate([x, y, -0.2]) cylinder(h = pcb_t + 0.4, d = 3.2, $fn = 16);

        // Secondary 20 x 20 mm M3 mounting holes (dia 3.2 mm).
        for (x = [-10.0, 10.0], y = [-10.0, 10.0])
            translate([x, y, -0.2]) cylinder(h = pcb_t + 0.4, d = 3.2, $fn = 16);
    }
}

module vtx_bec() {
    board_x = 12.0;
    board_y = 16.0;
    pcb_t = 1.2;
    corner = 1.2;

    // 12 x 16 x 1.2 mm step-down regulator PCB.
    hull()
        for (x = [-(board_x / 2 - corner), board_x / 2 - corner],
             y = [-(board_y / 2 - corner), board_y / 2 - corner])
            translate([x, y, 0]) cylinder(h = pcb_t, r = corner, $fn = 12);

    // Shielded buck inductor and ceramic filter capacitors reaching Z = 4.5 mm.
    translate([-3.0, -3.0, pcb_t - 0.2])
        cube([6.0, 6.0, 3.5]);
    translate([-4.0, 3.5, pcb_t - 0.2])
        cube([8.0, 3.0, 2.0]);
    translate([-4.0, -6.5, pcb_t - 0.2])
        cube([8.0, 2.5, 1.8]);
}
