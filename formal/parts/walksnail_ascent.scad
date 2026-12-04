// Visual representation of the Caddx Walksnail Ascent Lite Kit (WN13-4S09B):
//   - Micro FPV camera: 14 x 12 x 15 mm (1/2.8" sensor, 147 deg FOV), optical axis along -Y.
//   - VTX board: 30.5 x 30.5 x 3.5 mm (25 x 25 mm mounting holes) with IPEX-1 5.8 GHz antenna.

module walksnail_camera() {
    cam_w = 14.0;
    cam_h = 12.0;
    body_d = 8.5;
    total_d = 15.0;
    corner = 1.4;

    difference() {
        union() {
            // 14 x 12 mm micro FPV camera body (Y = 0..-8.5).
            rotate([90, 0, 0])
                hull()
                    for (x = [-(cam_w / 2 - corner), cam_w / 2 - corner],
                         z = [-(cam_h / 2 - corner), cam_h / 2 - corner])
                        translate([x, z, 0]) cylinder(h = body_d, r = corner, $fn = 16);

            // Wide-angle 147 deg front lens barrel extending to Y = -15.0 mm.
            rotate([90, 0, 0]) {
                translate([0, 0, body_d - 0.3]) cylinder(h = 3.3, d = 9.4, $fn = 24);
                translate([0, 0, body_d + 2.8]) cylinder(h = total_d - (body_d + 2.8), d1 = 9.4, d2 = 11.4, $fn = 24);
            }

            // Rear coaxial MIPI strain-relief boot heading back toward the VTX (+Y).
            translate([0, -0.5, -1.0])
                rotate([-90, 0, 0]) cylinder(h = 6.0, d = 2.6, $fn = 14);
        }

        // Side M2 camera mount holes.
        translate([0, -4.5, 0])
            rotate([0, 90, 0]) cylinder(h = cam_w + 0.6, d = 2.0, center = true, $fn = 14);

        // Recessed optical lens aperture facing -Y.
        translate([0, -(total_d - 1.8), 0])
            rotate([90, 0, 0]) cylinder(h = 2.2, d1 = 7.4, d2 = 9.2, $fn = 24);
    }
}

module walksnail_vtx() {
    board = 30.5;
    pcb_t = 1.6;
    total_h = 3.5;
    corner = 2.0;

    difference() {
        union() {
            // 30.5 x 30.5 mm VTX PCB.
            hull()
                for (x = [-(board / 2 - corner), board / 2 - corner],
                     y = [-(board / 2 - corner), board / 2 - corner])
                    translate([x, y, 0]) cylinder(h = pcb_t, r = corner, $fn = 16);

            // Top RF shield / heatsink cover bringing overall height to 3.5 mm.
            hull()
                for (x = [-9.5, 9.5], y = [-9.5, 9.5])
                    translate([x, y, pcb_t - 0.1]) cylinder(h = total_h - pcb_t + 0.1, r = 1.2, $fn = 14);

            // Front coaxial camera connector (-Y) and side JST 1.0 4-pin UART/power socket (+X).
            translate([-3.5, -(board / 2 - 1.5), pcb_t - 0.2]) cube([7.0, 3.0, 2.2]);
            translate([board / 2 - 3.2, -3.5, pcb_t - 0.2]) cube([3.2, 7.0, 2.4]);

            // Rear IPEX-1 antenna connector (+Y).
            translate([0, board / 2 - 2.2, pcb_t - 0.2]) cylinder(h = 2.2, d = 3.2, $fn = 14);
        }

        // Four 25 x 25 mm mounting holes (dia 2.2 mm).
        for (x = [-12.5, 12.5], y = [-12.5, 12.5])
            translate([x, y, -0.2]) cylinder(h = total_h + 0.4, d = 2.2, $fn = 14);
    }

    // 5.8 GHz IPEX-1 linear dipole antenna routed past the rear R-XSR, under Level 2, and out the +Y window.
    ant_path = [
        [0, board / 2 - 2.2, 2.8],
        [12.0, 24.0, 3.0],
        [12.0, 44.0, 3.5],
        [6.0, 62.0, 8.5],
        [0, 71.0, 20.0],
        [0, 75.0, 34.5],
    ];
    for (i = [0 : len(ant_path) - 2])
        hull()
            for (end = [i, i + 1])
                translate(ant_path[end]) sphere(d = 1.8, $fn = 12);
    // 5.8 GHz dipole sleeve at the rear tip.
    hull() {
        translate(ant_path[4]) sphere(d = 4.2, $fn = 16);
        translate(ant_path[5]) sphere(d = 4.2, $fn = 16);
    }
}
