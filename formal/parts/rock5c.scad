// Visual representation of the Radxa ROCK 5C single-board computer (RK3588S2).
// Official footprint: 85.0 x 56.0 mm PCB with 4 x dia 2.7 mm Raspberry Pi-standard mounting holes
// (58.0 x 49.0 mm spacing). Long 85 mm axis runs along Y with stacked RJ45 + 4x USB-A I/O facing +Y,
// USB-C power / full-size HDMI / 3.5 mm audio along +X, and 40-pin GPIO header along -X.
// Centred on XY with Z = 0 at the PCB underside.

module rock_5c() {
    pcb_w = 56.0;
    pcb_l = 85.0;
    pcb_t = 1.6;
    corner = 3.0;

    difference() {
        union() {
            // 56.0 x 85.0 x 1.6 mm main PCB with rounded corners.
            hull()
                for (x = [-(pcb_w / 2 - corner), pcb_w / 2 - corner],
                     y = [-(pcb_l / 2 - corner), pcb_l / 2 - corner])
                    translate([x, y, 0]) cylinder(h = pcb_t, r = corner, $fn = 16);

            // Rear (+Y) I/O bank overhanging +2.0 mm past Y = +42.5 (to Y = +44.5 mm):
            // Dual stacked USB 2.0 Type-A (-X side, 13.5 x 17.5 x 15.5 mm).
            translate([-24.75, 27.0, pcb_t - 0.2]) cube([13.5, 17.5, 15.7]);
            // Dual stacked USB 3.0 Type-A (centre, 13.5 x 17.5 x 15.5 mm).
            translate([-6.75, 27.0, pcb_t - 0.2]) cube([13.5, 17.5, 15.7]);
            // Gigabit RJ45 Ethernet port (+X side, 16.0 x 21.0 x 13.5 mm).
            translate([10.0, 23.5, pcb_t - 0.2]) cube([16.0, 21.0, 13.7]);

            // Side (+X) I/O bank: USB-C power, full-size HDMI 2.1, and 3.5 mm audio jack.
            translate([21.5, -35.5, pcb_t - 0.2]) cube([8.0, 9.0, 3.4]);
            translate([18.0, -21.5, pcb_t - 0.2]) cube([11.5, 15.0, 6.2]);
            translate([17.0, 1.0, pcb_t - 0.2]) cube([11.5, 6.5, 5.7]);
            translate([27.5, 4.25, pcb_t + 2.8])
                rotate([0, 90, 0]) cylinder(h = 2.6, d = 5.4, $fn = 16);

            // 40-pin GPIO header running along the -X edge (51.0 x 5.1 x 8.5 mm).
            translate([-26.5, -35.5, pcb_t - 0.2]) cube([5.1, 51.0, 8.7]);

            // Rockchip RK3588S2 SoC, LPDDR4x memory, and Wi-Fi 6 / BT 5.4 RF shield module.
            translate([-9.5, -20.5, pcb_t - 0.2]) cube([17.0, 17.0, 2.2]);
            translate([-7.5, 0.5, pcb_t - 0.2]) cube([15.0, 10.0, 1.6]);
            translate([-19.0, -35.0, pcb_t - 0.2]) cube([12.0, 12.0, 2.4]);

            // Front (-Y) MIPI CSI / DSI and PCIe FPC ribbon headers.
            translate([-14.0, -41.2, pcb_t - 0.2]) cube([17.0, 3.2, 4.5]);
            translate([5.5, -41.2, pcb_t - 0.2]) cube([14.0, 3.2, 4.5]);
        }

        // Four dia 2.7 mm Raspberry Pi-standard mounting holes (49.0 x 58.0 mm spacing).
        for (x = [-24.5, 24.5], y = [-39.0, 19.0])
            translate([x, y, -0.2]) cylinder(h = pcb_t + 0.4, d = 2.7, $fn = 14);

        // Recessed rear USB-A and RJ45 port openings on Y = +44.5 mm.
        for (x = [-18.0, 0.0], z = [5.4, 13.0])
            translate([x, 43.2, z]) cube([11.5, 3.0, 4.6], center = true);
        translate([18.0, 43.2, 8.4]) cube([12.4, 3.0, 9.6], center = true);

        // Recessed full-size HDMI aperture on X = +29.5 mm.
        translate([28.4, -14.0, pcb_t + 3.0]) cube([2.6, 12.4, 3.8], center = true);
    }
}
