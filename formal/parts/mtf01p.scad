// Visual representation of the MicoAir MTF-01P 2-in-1 optical flow & 12 m LiDAR module.
// Outer envelope 33.2 x 20.8 x 16.8 mm, mounting holes 24.3 x 12 mm (dia 2.5 mm).
// Centred on XY with Z = 0 at the downward-facing optical lens face.

module optical_flow_lidar() {
    length = 33.2;
    width = 20.8;
    height = 16.8;
    corner = 2.0;

    difference() {
        union() {
            // Main injection-moulded housing.
            hull()
                for (x = [-(length / 2 - corner), length / 2 - corner],
                     y = [-(width / 2 - corner), width / 2 - corner])
                    translate([x, y, 0]) cylinder(h = height, r = corner, $fn = 16);

            // Slight bottom lens surround bezels on the downward-facing sensing surface.
            translate([-8.0, 0, 0]) cylinder(h = 1.0, d = 7.4, $fn = 20);
            for (x = [2.5, 10.5])
                translate([x, 0, 0]) cylinder(h = 1.0, d = 7.2, $fn = 20);
        }

        // Four corner mounting holes (24.3 x 12 mm, dia 2.5 mm).
        for (x = [-12.15, 12.15], y = [-6.0, 6.0])
            translate([x, y, -0.2]) cylinder(h = height + 0.4, d = 2.5, $fn = 16);

        // Recessed PMW3901 optical flow lens aperture (42 deg FOV) on Z = 0.
        translate([-8.0, 0, -0.2]) cylinder(h = 2.6, d = 5.4, $fn = 20);

        // Dual recessed ToF laser LiDAR emitter and receiver optical barrels (1.5 deg FOV) on Z = 0.
        for (x = [2.5, 10.5])
            translate([x, 0, -0.2]) cylinder(h = 3.2, d = 5.2, $fn = 20);

        // 4-pin SH1.0 UART socket on the upper rear face (+Y).
        translate([0, width / 2 - 1.5, height - 3.6])
            cube([6.8, 3.4, 3.8], center = true);

        // Identifying mark on the front face (-Y) visible through the forward bay.
        translate([0, -(width / 2 - 0.5), height / 2 + 1.0])
            rotate([90, 0, 0])
                linear_extrude(height = 0.8)
                    text("MTF-01P", size = 3.0, font = "DejaVu Sans:style=Bold",
                         halign = "center", valign = "center", $fn = 12);
    }
}
