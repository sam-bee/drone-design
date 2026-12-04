use <battery.scad>
use <cuav.scad>
use <mtf01p.scad>
use <rock5c.scad>
use <rxsr.scad>
use <walksnail_ascent.scad>

$fn = 36;

// Specified layout and hardware dimensions (mm).
arm_count = 6;
propeller_diameter = 101.6;                         // 4 in
propeller_radius = propeller_diameter / 2;          // 50.8 mm
rotor_spacing_ratio = 1.59;
motor_radius = propeller_diameter * rotor_spacing_ratio;  // 161.544 mm (opposing: 323.088 mm)
motor_diameter = 20.8;                              // EMAX RS1606-3300KV
motor_height = 28.1;
bell_height = 17;

// Provisional monocoque airframe, propeller pitch, and vertical component stack (mm).
// Structural details, shell thickness, and exact layout will be refined as James's design matures.
body_waist_radius = 61;                             // Central monocoque waist outer radius (clears 85x56 mm ROCK 5C)
lower_deck_z = 8;                                   // Level 1: battery, ventral MTF-01P & rear R-XSR deck top
vtx_deck_z = 34;                                    // Level 2: Walksnail Ascent Lite VTX deck top
sbc_deck_z = 42;                                    // Level 3: Radxa ROCK 5C companion computer deck top
fc_deck_z = 64.5;                                   // Level 4: flight controller deck top
upper_deck_z = 86;                                  // Level 5: navigation puck crown top
arm_pod_diameter = 22;                              // Clears 12x12 mm M2 bolt pattern and 20.8 mm bell
arm_pod_thickness = 6;
motor_base_z = 32;
propeller_base_z = motor_base_z + bell_height + 1;  // 50 mm
propeller_pitch = 50.8;                             // Provisional 2 in geometric pitch
foot_radius = 67;                                   // Integrated monocoque landing pad ring radius

battery_pos = [0, 0, lower_deck_z];
sensor_pos = [0, -28, 5];                           // Level 1 ventral bay: MTF-01P optical face flush at Z = 5 mm
rx_pos = [0, 32, lower_deck_z];                     // Level 1 rear deck: FrSky R-XSR with V-antennas exiting +Y
vtx_pos = [0, 0, vtx_deck_z];                       // Level 2 centre: Walksnail Ascent Lite VTX + rear 5.8 GHz antenna
camera_pos = [0, -58, 36];                          // Front nose mount (-Y): Walksnail Ascent Lite 14x12x15 mm camera
sbc_pos = [0, 0, sbc_deck_z];                       // Level 3 centre: Radxa ROCK 5C (85x56 mm, RJ45/USB-A facing +Y)
fc_pos = [0, 0, fc_deck_z];
puck_pos = [0, 0, upper_deck_z];

// The animation entry point sets this while reusing the same geometry and dimensions.
animation_export = false;

// Sculpted single-piece monocoque central shell with five vertical component levels
// (Level 1 battery/MTF-01P/R-XSR, Level 2 VTX, Level 3 ROCK 5C, Level 4 FC, Level 5 GNSS crown)
// and wide arched side bays so internal electronics remain visible, cooled, and port-accessible.
module monocoque_core() {
    difference() {
        // Continuous revolved outer fuselage envelope with smooth belly-to-crown curvature.
        rotate_extrude($fn = 48)
            polygon([
                [0, 5], [51, 5], [56, 9], [59, 18], [body_waist_radius, 32],
                [body_waist_radius, 52], [58, 66], [52, 76], [42, 82], [32, upper_deck_z],
                [0, upper_deck_z]
            ]);

        // Hollow internal electronics bay spanning Levels 1-4 (clears battery, VTX, ROCK 5C & FC).
        translate([0, 0, lower_deck_z])
            rotate_extrude($fn = 48)
                polygon([
                    [0, 0], [51.5, 0], [53.5, 10], [55.0, 24], [55.0, 46],
                    [52.0, 58], [45.0, 68], [33.0, 74.5], [0, 74.5]
                ]);

        // Six wide arched side openings between the arm-root structural ribs.
        for (i = [0 : arm_count - 1])
            rotate([0, 0, i * 360 / arm_count + 30])
                translate([53, 0, 0])
                    hull() {
                        translate([0, -16, 15]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0,  16, 15]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0, -17, 48]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0,  17, 48]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0, -11, 71]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0,  11, 71]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                    }

        // Shallow underside channel so the battery retaining strap clears the belly cleanly.
        translate([0, 0, 4.9])
            cube([13, 30, 1.4], center = true);

        // Ventral cutout for the downward-facing MTF-01P optical flow & LiDAR bay.
        translate([sensor_pos[0], sensor_pos[1], sensor_pos[2] + 1.5])
            cube([34.0, 21.6, 4.0], center = true);
    }

    // Level 2 VTX deck (30.5 x 30.5 mm Walksnail Ascent Lite) tied into all six ribs,
    // with a forward tab supporting the four MTF-01P ventral mounting bosses.
    translate([0, 0, vtx_deck_z - 2.5]) {
        hull()
            for (x = [-14, 14], y = [-14, 14])
                translate([x, y, 0]) cylinder(h = 2.5, d = 6, $fn = 16);
        hull()
            for (x = [-12.15, 12.15], y = [-6.0, 12.0])
                translate([sensor_pos[0] + x, sensor_pos[1] + y, 0]) cylinder(h = 2.5, d = 6, $fn = 16);
        for (i = [0 : arm_count - 1])
            rotate([0, 0, i * 360 / arm_count])
                hull() {
                    translate([14, 0, 0]) cylinder(h = 2.5, d = 8, $fn = 16);
                    translate([54, 0, 0]) cylinder(h = 2.5, d = 8, $fn = 16);
                }
    }

    // Four vertical mounting bosses (24.3 x 12 mm spacing) suspending the MTF-01P
    // from the underside of the Level 2 deck down into the ventral bay.
    for (x = [-12.15, 12.15], y = [-6.0, 6.0])
        translate([sensor_pos[0] + x, sensor_pos[1] + y, sensor_pos[2] + 16.8])
            cylinder(h = (vtx_deck_z - 2.5) - (sensor_pos[2] + 16.8) + 0.5, d = 4.5, $fn = 16);

    // Level 3 companion-computer deck (85 x 56 mm Radxa ROCK 5C) tied into all six ribs.
    translate([0, 0, sbc_deck_z - 2.5]) {
        hull()
            for (x = [-24, 24], y = [-38.5, 38.5])
                translate([x, y, 0]) cylinder(h = 2.5, d = 8, $fn = 20);
        for (i = [0 : arm_count - 1])
            rotate([0, 0, i * 360 / arm_count])
                hull() {
                    translate([24, 0, 0]) cylinder(h = 2.5, d = 8, $fn = 16);
                    translate([54, 0, 0]) cylinder(h = 2.5, d = 8, $fn = 16);
                }
    }

    // Level 4 flight-controller deck tied seamlessly into the six monocoque shell ribs.
    translate([0, 0, fc_deck_z - 3]) {
        hull()
            for (x = [-17, 17], y = [-26, 26])
                translate([x, y, 0]) cylinder(h = 3, d = 8, $fn = 20);
        for (i = [0 : arm_count - 1])
            rotate([0, 0, i * 360 / arm_count])
                hull() {
                    translate([20, 0, 0]) cylinder(h = 3, d = 10, $fn = 16);
                    translate([51.5, 0, 0]) cylinder(h = 3, d = 10, $fn = 16);
                }
    }

    // Twin sculpted monocoque nose cheeks cradling the Walksnail Ascent Lite micro camera.
    for (side = [-1, 1]) {
        hull() {
            translate([side * 26.5, -52.5, camera_pos[2] - 4]) sphere(d = 5.0, $fn = 14);
            translate([side * 26.5, -52.5, camera_pos[2] + 4]) sphere(d = 5.0, $fn = 14);
            translate([side * 8.2, camera_pos[1] - 4.0, camera_pos[2] - 3.5]) sphere(d = 3.2, $fn = 14);
            translate([side * 8.2, camera_pos[1] - 4.0, camera_pos[2] + 3.5]) sphere(d = 3.2, $fn = 14);
        }
    }
}

// Smooth integrated landing leg descending from each arm-root waist down to a flat pad on Z = 0.
module monocoque_foot() {
    hull() {
        translate([foot_radius, 0, 0]) cylinder(h = 2, d = 11, $fn = 20);
        translate([foot_radius - 5, 0, 10]) scale([1.0, 0.9, 1.0]) sphere(d = 8.5, $fn = 16);
    }
    hull() {
        translate([foot_radius - 5, 0, 10]) scale([1.0, 0.9, 1.0]) sphere(d = 8.5, $fn = 16);
        translate([body_waist_radius - 3, 0, 20]) scale([1.1, 1.3, 1.0]) sphere(d = 12, $fn = 16);
    }
}

// Streamlined tapered arm flowing smoothly out of the monocoque waist to the motor pod.
module monocoque_arm() {
    // Wide faired root transition blending continuously into the central shell.
    hull() {
        translate([body_waist_radius - 4, 0, 26]) scale([0.75, 1.45, 1.05]) sphere(d = 18, $fn = 18);
        translate([body_waist_radius + 24, 0, 27.5]) scale([0.85, 1.0, 0.72]) sphere(d = 13, $fn = 18);
    }
    // Tapered oval-section arm boom spanning out to the 4-inch clearance radius.
    hull() {
        translate([body_waist_radius + 24, 0, 27.5]) scale([0.85, 1.0, 0.72]) sphere(d = 13, $fn = 18);
        translate([motor_radius - 13, 0, motor_base_z - arm_pod_thickness / 2])
            scale([0.85, 1.0, 0.68]) sphere(d = 10, $fn = 18);
    }
    // Smooth flare into the circular motor mount pod.
    hull() {
        translate([motor_radius - 13, 0, motor_base_z - arm_pod_thickness / 2])
            scale([0.85, 1.0, 0.68]) sphere(d = 10, $fn = 18);
        translate([motor_radius, 0, motor_base_z - arm_pod_thickness])
            cylinder(h = arm_pod_thickness, d1 = arm_pod_diameter - 3, d2 = arm_pod_diameter, $fn = 32);
    }
}

module printed_airframe() {
    monocoque_core();
    for (i = [0 : arm_count - 1])
        rotate([0, 0, i * 360 / arm_count]) {
            monocoque_foot();
            monocoque_arm();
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

// Each section gives radius, trailing and leading chord coordinates, and thickness
// for a 4-inch (101.6 mm) two-blade propeller. Near the hub, limit twist to 10 mm.
blade_sections = [
    [2,  -2.0, 2.0, 1.4],
    [5,  -2.2, 2.2, 1.4],
    [10, -4.0, 3.3, 1.3],
    [12, -4.7, 3.6, 1.25],
    [18, -5.3, 3.5, 1.15],
    [24, -5.4, 2.8, 1.05],
    [32, -4.8, 2.7, 0.95],
    [40, -4.1, 2.4, 0.75],
    [47, -2.2, 1.3, 0.50],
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

// The moving mesh is authored around its shaft pivot at the propeller blade plane.
module rotor() {
    translate([0, 0, motor_base_z - propeller_base_z]) motor_rotor();
    propeller();
}

module fixed_assembly() {
    printed_airframe();
    translate(battery_pos) battery_pack();
    translate(sensor_pos) optical_flow_lidar();
    translate(rx_pos) rc_receiver();
    translate(vtx_pos) walksnail_vtx();
    translate(camera_pos) walksnail_camera();
    translate(sbc_pos) rock_5c();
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
