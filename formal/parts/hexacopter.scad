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
propeller_pitch = 50.8;

// The animation entry point sets this while reusing the same geometry and dimensions.
animation_export = false;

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

module motor_stator() {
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

    // Short lead stubs indicate the three motor wires without fixing a routing.
    for (y = [-1.5, 0, 1.5])
        hull() {
            translate([-4, y, 2.2]) sphere(d = 1.2, $fn = 12);
            translate([-17, y, 2]) sphere(d = 1.2, $fn = 12);
        }
}

module motor_rotor() {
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

}

// Each section gives radius, trailing and leading chord coordinates, and thickness.
// Near the hub, limit the twist to the angle at 10 mm to form a practical root.
blade_sections = [
    [2,  -2,   2,   1.4],
    [5,  -2.2, 2.2, 1.4],
    [10, -3.9, 3.2, 1.3],
    [12, -4.5, 3.5, 1.2],
    [18, -5,   3.3, 1.1],
    [24, -5,   2.5, 1],
    [30, -4.4, 2.5, 0.9],
    [38, -3.7, 2.2, 0.7],
    [43, -1.8, 1.1, 0.45],
    [propeller_radius, -0.15, 0.15, 0.2]
];

function blade_point(section, corner) =
    let(r = section[0], trailing = section[1], leading = section[2],
        chord_centre = (trailing + leading) / 2,
        y = corner == 0 ? trailing : corner == 2 ? leading : chord_centre,
        thickness_offset = corner == 1 ? -section[3] / 2 : corner == 3 ? section[3] / 2 : 0,
        pitch_angle = atan(propeller_pitch / (2 * PI * max(r, 10))))
    [r, y, 1 + y * tan(pitch_angle) + thickness_offset];

module blade() {
    points = [for (section = blade_sections, corner = [0 : 3]) blade_point(section, corner)];
    last = 4 * (len(blade_sections) - 1);
    faces = concat(
        [[3, 2, 1], [3, 1, 0]],
        [for (i = [0 : len(blade_sections) - 2], j = [0 : 3],
              triangle = [0 : 1])
            let(a = 4 * i + j, b = 4 * i + (j + 1) % 4,
                c = 4 * (i + 1) + (j + 1) % 4, d = 4 * (i + 1) + j)
            triangle == 0 ? [a, b, c] : [a, c, d]],
        [[last, last + 1, last + 2], [last, last + 2, last + 3]]
    );
    polyhedron(points = points, faces = faces, convexity = 10);
}

module propeller() {
    // The hub rests on the motor bell. A flanged nut holds it on the M5 shaft.
    translate([0, 0, -1]) cylinder(h = 4, d = 10);
    translate([0, 0, 2.8]) cylinder(h = 1.2, d = 10.5);
    translate([0, 0, 3.8]) cylinder(h = 4.3, d = 9.2, $fn = 6);
    translate([0, 0, 8]) cylinder(h = 0.8, d1 = 7.8, d2 = 7.2);
    for (angle = [0, 180])
        rotate([0, 0, angle])
            blade();
}

battery_pos = [0, -46, 24.8];
fc_pos = [0, 0, 38];
puck_pos = [0, 46, 56];

module equipment_supports() {
    // Low nose tray joined to the body by two rails.
    pack_y = battery_pos[1];
    for (x = [-15, 15])
        hull() {
            translate([x, -19, 19]) cylinder(h = 4, d = 6);
            translate([x, pack_y, 21]) cylinder(h = 4, d = 6);
        }
    hull()
        for (x = [-24, 24], y = [-10, 10])
            translate([x, pack_y + y, 22]) cylinder(h = 3, d = 5);

    // Four pads lift the controller clear of the raised plate.
    for (x = [-13, 13], y = [-16, 16])
        translate([x, y, 33]) cylinder(h = 5.2, d = 7);

    // Low tail bracket and short mast keep the puck above the controller.
    puck_y = puck_pos[1];
    hull() {
        for (x = [-9, 9])
            translate([x, 20, 21]) cylinder(h = 4, d = 6);
        translate([0, puck_y, 23]) cylinder(h = 4, d = 11);
    }
    translate([0, puck_y, 26]) cylinder(h = 4, d1 = 11, d2 = 6);
    translate([0, puck_y, 29.5]) cylinder(h = 24, d = 5);
    translate([0, puck_y, 53]) cylinder(h = 3.2, d1 = 6, d2 = 16);
}

module printed_airframe() {
    body();
    equipment_supports();
    for (x = [-1, 1], y = [-1, 1])
        scale([x, y, 1]) landing_foot();
    for (i = [0 : arm_count - 1])
        rotate([0, 0, i * 360 / arm_count])
            arm();
}

module equipment() {
    equipment_supports();
    translate(battery_pos) battery_pack();
    translate(fc_pos) flight_controller();
    translate(puck_pos) navigation_puck();
}

// The moving mesh is authored around its shaft pivot at the propeller blade plane.
module rotor() {
    translate([0, 0, motor_base_z - propeller_base_z]) motor_rotor();
    propeller();
}

module fixed_assembly() {
    printed_airframe();
    translate(battery_pos) battery_pack();
    translate(fc_pos) flight_controller();
    translate(puck_pos) navigation_puck();

    for (i = [0 : arm_count - 1])
        rotate([0, 0, i * 360 / arm_count])
            translate([motor_radius, 0, motor_base_z]) motor_stator();
}

module rotors() {
    for (i = [0 : arm_count - 1])
        rotate([0, 0, i * 360 / arm_count])
            translate([motor_radius, 0, propeller_base_z])
                if (i % 2 == 1)
                    mirror([0, 1, 0]) rotor();
                else
                    rotor();
}

if (!animation_export) {
    fixed_assembly();
    rotors();
}
