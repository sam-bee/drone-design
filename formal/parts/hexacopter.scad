$fn = 36;

arm_count = 6;
body_diameter = 70;
motor_radius = 120;
motor_diameter = 20.8;
motor_height = 28.1;
motor_base_z = 22;
propeller_radius = 45;
propeller_base_z = 53;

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
    cylinder(h = 5, d = 17);
    translate([0, 0, 4])
        cylinder(h = motor_height - 6.5, d = motor_diameter);
    translate([0, 0, motor_height - 3])
        cylinder(h = 3, d1 = motor_diameter, d2 = 18.8);
    translate([0, 0, motor_height - 0.5])
        cylinder(h = 7, d = 5);
}

module propeller() {
    translate([0, 0, -1]) cylinder(h = 3.5, d = 12);
    for (angle = [0, 180])
        rotate([0, 0, angle])
            linear_extrude(height = 2)
                polygon([
                    [2, -2], [12, -4.5], [24, -5], [38, -3.7],
                    [propeller_radius, 0], [42, 1.8], [34, 2.5],
                    [16, 3.5], [2, 2]
                ]);
}

body();
for (x = [-1, 1], y = [-1, 1])
    scale([x, y, 1]) landing_foot();

for (i = [0 : arm_count - 1])
    rotate([0, 0, i * 360 / arm_count]) {
        arm();
        translate([motor_radius, 0, motor_base_z]) motor();
        translate([motor_radius, 0, propeller_base_z]) propeller();
    }
