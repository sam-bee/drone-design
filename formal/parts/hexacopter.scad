use <battery.scad>
use <cuav.scad>

$fn = 36;

arm_count = 6;
body_diameter = 70;
motor_radius = 120;
motor_diameter = 20.8;
motor_height = 28.1;
motor_base_z = 22;
bell_height = 17;
propeller_radius = 45;
propeller_base_z = motor_base_z + bell_height + 1;

module body() {
    translate([0, 0, 13])
        cylinder(h = 5, d1 = 62, d2 = body_diameter, $fn = 6);
    translate([0, 0, 18])
        cylinder(h = 8, d = body_diameter, $fn = 6);
    difference() {
        translate([0, 0, 25])
            cylinder(h = 9, d1 = 62, d2 = 56, $fn = 6);
        for (x = [-8, 0, 8])
            hull() {
                translate([x, 8, 32]) cylinder(h = 3, d = 3);
                translate([x, 17, 32]) cylinder(h = 3, d = 3);
            }
    }
}

module landing_foot() {
    hull() {
        translate([24, 19, 0]) cylinder(h = 3, d = 12);
        translate([16, 13, 12]) cylinder(h = 3, d = 8);
    }
}

module arm() {
    translate([0, 0, 16])
        linear_extrude(height = 7) {
            polygon([
                [20, -8], [motor_radius - 25, -5], [motor_radius, -10],
                [motor_radius, 10], [motor_radius - 25, 5], [20, 8]
            ]);
            translate([motor_radius, 0]) circle(d = 24);
        }
}

module motor() {
    // Four-lobed mounting foot and a simplified stator visible inside the bell.
    difference() {
        for (x = [-6, 6], y = [-6, 6])
            hull() {
                cylinder(h = 2.5, d = 8);
                translate([x, y, 0]) cylinder(h = 2.5, d = 5);
            }
        for (x = [-6, 6], y = [-6, 6])
            translate([x, y, -0.1]) cylinder(h = 2.7, d = 2);
    }
    cylinder(h = 15, d = 9.5);
    for (angle = [0 : 40 : 320])
        rotate([0, 0, angle])
            translate([6.6, 0, 2]) cylinder(h = 12.8, d = 3.8, $fn = 16);

    // Open underside and radial openings in the top of the outrunner bell.
    translate([0, 0, 4.2])
        difference() {
            cylinder(h = 10.5, d = motor_diameter);
            translate([0, 0, -0.1]) cylinder(h = 10.7, d = 16.4);
        }
    translate([0, 0, 14.5])
        difference() {
            cylinder(h = bell_height - 14.5, d1 = motor_diameter, d2 = 19.8);
            for (angle = [0 : 60 : 300])
                rotate([0, 0, angle])
                    hull() {
                        translate([4.3, 0, -0.1]) cylinder(h = 2.7, d = 2.6, $fn = 12);
                        for (side = [-1, 1])
                            translate([8.2, 2.1 * side, -0.1])
                                cylinder(h = 2.7, d = 2.3, $fn = 12);
                    }
        }

    // The M5 shaft ends at the quoted overall motor length.
    translate([0, 0, bell_height - 0.5]) cylinder(h = motor_height - bell_height + 0.5, d = 5);

    // Short lead stubs indicate the three motor wires without fixing a routing.
    for (y = [-1.5, 0, 1.5])
        hull() {
            translate([-4, y, 2.2]) sphere(d = 1.2, $fn = 12);
            translate([-17, y, 2]) sphere(d = 1.2, $fn = 12);
        }
}

module propeller() {
    // The hub rests on the motor bell. A flanged nut holds it on the M5 shaft.
    translate([0, 0, -1]) cylinder(h = 4, d = 10);
    translate([0, 0, 2.8]) cylinder(h = 1.2, d = 10.5);
    translate([0, 0, 3.8]) cylinder(h = 4.3, d = 9.2, $fn = 6);
    translate([0, 0, 8]) cylinder(h = 0.8, d1 = 7.8, d2 = 7.2);
    for (angle = [0, 180])
        rotate([0, 0, angle])
            linear_extrude(height = 2)
                polygon([
                    [2, -2], [12, -4.5], [24, -5], [38, -3.7],
                    [propeller_radius, 0], [42, 1.8], [34, 2.5],
                    [16, 3.5], [2, 2]
                ]);
}

module equipment() {
    // Low nose tray joined to the body by two rails.
    pack_y = -46;
    for (x = [-15, 15])
        hull() {
            translate([x, -19, 19]) cylinder(h = 4, d = 6);
            translate([x, pack_y, 21]) cylinder(h = 4, d = 6);
        }
    hull()
        for (x = [-24, 24], y = [-10, 10])
            translate([x, pack_y + y, 22]) cylinder(h = 3, d = 5);
    translate([0, pack_y, 24.8]) battery_pack();

    // Four pads lift the controller clear of the raised plate.
    for (x = [-13, 13], y = [-16, 16])
        translate([x, y, 33]) cylinder(h = 5.2, d = 7);
    translate([0, 0, 38]) flight_controller();

    // Low tail bracket and short mast keep the puck above the controller.
    puck_y = 46;
    hull() {
        for (x = [-9, 9])
            translate([x, 20, 21]) cylinder(h = 4, d = 6);
        translate([0, puck_y, 23]) cylinder(h = 4, d = 11);
    }
    translate([0, puck_y, 26]) cylinder(h = 4, d1 = 11, d2 = 6);
    translate([0, puck_y, 29.5]) cylinder(h = 24, d = 5);
    translate([0, puck_y, 53]) cylinder(h = 3.2, d1 = 6, d2 = 16);
    translate([0, puck_y, 56]) navigation_puck();
}

body();
equipment();
for (x = [-1, 1], y = [-1, 1])
    scale([x, y, 1]) landing_foot();

for (i = [0 : arm_count - 1])
    rotate([0, 0, i * 360 / arm_count]) {
        arm();
        translate([motor_radius, 0, motor_base_z]) motor();
        translate([motor_radius, 0, propeller_base_z]) propeller();
    }
