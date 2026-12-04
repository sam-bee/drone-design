use <battery.scad>
use <cuav.scad>
use <mtf01p.scad>
use <rock5c.scad>
use <rxsr.scad>
use <ups.scad>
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
hex_radius = 66;                                    // Regular-hexagon central hub circumradius (~114 mm across flats)
belly_z = 32;                                       // Continuous flat undercarriage plane (hexagon hub + arm undersides)
lower_deck_z = 35;                                  // Level 1: 5 V UPS, Walksnail VTX, rear R-XSR & flush -X MTF-01P bay
sbc_deck_z = 64;                                    // Level 2: Radxa ROCK 5C companion computer deck top
fc_deck_z = 86.5;                                   // Level 3: flight controller deck top
upper_deck_z = 108;                                 // Level 4: navigation puck crown top
arm_pod_diameter = 22;                              // Clears 12x12 mm M2 bolt pattern and 20.8 mm bell
arm_pod_thickness = 6;
motor_base_z = belly_z + arm_pod_thickness;         // 38 mm (directly atop the flat Z = 32 mm undercarriage)
propeller_base_z = motor_base_z + bell_height + 1;  // 56 mm
propeller_pitch = 50.8;                             // Provisional 2 in geometric pitch
foot_radius = 78;                                   // Integrated monocoque landing pad ring radius (clears underslung 4S pack)

battery_pos = [0, 0, 6];                            // Underslung Tattu 4S 1800 mAh 75C (106x36x25 mm, 6 mm ground clearance)
sensor_pos = [-38.5, 0, belly_z];                   // Flush with flat Z = 32 mm hex underside, rotated 90 deg clear of battery FOV
ups_pos = [0, -15, 38.5];                           // Level 1 forward-centre: taped 5 V UPS on 3.5 mm rails over front belly strap
vtx_pos = [0, 20, 38.5];                            // Level 1 rear-centre: Walksnail Ascent Lite VTX on 3.5 mm M2 standoffs over rear strap
rx_pos = [0, 45, lower_deck_z];                     // Level 1 rear deck: FrSky R-XSR with V-antennas exiting +Y
camera_pos = [0, -57, 41];                          // Front flat hex face (-Y): Walksnail Ascent Lite 14x12x15 mm camera
sbc_pos = [0, 0, sbc_deck_z];                       // Level 2 centre: Radxa ROCK 5C (85x56 mm, RJ45/USB-A facing +Y)
fc_pos = [0, 0, fc_deck_z];
puck_pos = [0, 0, upper_deck_z];
puck_height = 16;

// The animation entry point sets this while reusing the same geometry and dimensions.
animation_export = false;

module loft_slice(r, z, fillet = 0, sides = 6) {
    translate([0, 0, z])
        linear_extrude(height = 0.2)
            if (fillet > 0)
                offset(r = fillet, $fn = 24) circle(r = r - fillet, $fn = sides);
            else
                circle(r = r, $fn = sides);
}

// 2D planform of the single continuous flat undercarriage plate spanning the regular-hexagon
// central hub base and the undersides of all six arms out to the circular motor pods.
module undercarriage_2d() {
    offset(r = -6, $fn = 20) offset(r = 6, $fn = 20) {
        circle(r = hex_radius, $fn = 6);
        for (i = [0 : arm_count - 1])
            rotate([0, 0, i * 360 / arm_count]) {
                hull() {
                    translate([hex_radius - 6, 0]) circle(d = 16, $fn = 20);
                    translate([motor_radius - 13, 0]) circle(d = 10, $fn = 20);
                }
                hull() {
                    translate([motor_radius - 13, 0]) circle(d = 10, $fn = 20);
                    translate([motor_radius, 0]) circle(d = arm_pod_diameter, $fn = 32);
                }
            }
    }
}

// Sculpted single-piece monocoque central shell rising from a regular-hexagon base on the
// continuous flat Z = 32 mm undercarriage into a circular crown collar, with four internal levels
// (Level 1 VTX/R-XSR/MTF-01P, Level 2 ROCK 5C, Level 3 FC, Level 4 GNSS crown) and arched flat-face bays.
module monocoque_core() {
    difference() {
        union() {
            // Single continuous flat undercarriage plate spanning the regular hexagon and all six arms.
            translate([0, 0, belly_z])
                linear_extrude(height = lower_deck_z - belly_z)
                    undercarriage_2d();

            // Lofted hexagonal-base monocoque dome tapering smoothly into the circular GNSS crown.
            hull() { loft_slice(hex_radius, belly_z, 0, 6); loft_slice(hex_radius + 1, 42, 2, 6); }
            hull() { loft_slice(hex_radius + 1, 42, 2, 6); loft_slice(hex_radius + 1, 80, 3, 6); }
            hull() { loft_slice(hex_radius + 1, 80, 3, 6); loft_slice(58, 92, 8, 6); }
            hull() { loft_slice(58, 92, 8, 6); loft_slice(46, 102, 14, 6); }
            hull() { loft_slice(46, 102, 14, 6); loft_slice(32, upper_deck_z - 0.2, 0, 48); }
        }

        // Hollow internal electronics bay spanning Levels 1-3 (clears UPS, VTX, R-XSR, MTF-01P, ROCK 5C & FC).
        hull() { loft_slice(59.5, lower_deck_z, 2, 6); loft_slice(60.0, 81, 3, 6); }
        hull() { loft_slice(60.0, 81, 3, 6); loft_slice(51.5, 92, 7, 6); }
        hull() { loft_slice(51.5, 92, 7, 6); loft_slice(33.0, upper_deck_z - 3.7, 0, 48); }

        // Six wide arched openings centred on the six flat hexagonal faces.
        for (i = [0 : arm_count - 1])
            rotate([0, 0, i * 360 / arm_count + 30])
                translate([55, 0, 0])
                    hull() {
                        translate([0, -16, 41]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0,  16, 41]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0, -17, 72]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0,  17, 72]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0, -11, 93]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0,  11, 93]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                    }

        // Twin belly strap pass-through slots at Y = +/-22 mm for the underslung 4S battery straps.
        for (y = [-22.0, 22.0], side = [-1, 1])
            translate([side * 19.5, y, belly_z + 1.5])
                cube([3.2, 11.0, 8.0], center = true);

        // Flush ventral cutout in the flat hexagonal undercarriage for the downward MTF-01P (rotated 90 deg).
        translate([sensor_pos[0], sensor_pos[1], belly_z + 1.5])
            cube([21.6, 34.0, 5.0], center = true);
    }

    // Twin Level 1 support rails (Z = 35..39.0 mm) outside the front battery strap slots
    // seating the 45 mm UPS LiPo underside cleanly while leaving the strap tunnel and tape bands clear.
    for (side = [-1, 1])
        translate([side * 22.4, ups_pos[1], lower_deck_z + 1.75])
            cube([2.4, 33.0, 4.5], center = true);

    // Four 3.5 mm M2 standoffs (25 x 25 mm spacing) seating the Walksnail VTX above the rear battery strap.
    for (x = [-12.5, 12.5], y = [-12.5, 12.5])
        translate([vtx_pos[0] + x, vtx_pos[1] + y, lower_deck_z - 0.5])
            cylinder(h = vtx_pos[2] - lower_deck_z + 0.5, d = 4.2, $fn = 16);

    // Level 2 companion-computer deck (85 x 56 mm Radxa ROCK 5C) tied into all six hex corner ribs,
    // with a -X side shelf suspending the four MTF-01P ventral mounting bosses.
    translate([0, 0, sbc_deck_z - 2.5]) {
        hull()
            for (x = [-24, 24], y = [-38.5, 38.5])
                translate([x, y, 0]) cylinder(h = 2.5, d = 8, $fn = 20);
        hull()
            for (x = [-6.0, 14.0], y = [-12.15, 12.15])
                translate([sensor_pos[0] + x, sensor_pos[1] + y, 0]) cylinder(h = 2.5, d = 6, $fn = 16);
        for (i = [0 : arm_count - 1])
            rotate([0, 0, i * 360 / arm_count])
                hull() {
                    translate([24, 0, 0]) cylinder(h = 2.5, d = 8, $fn = 16);
                    translate([58, 0, 0]) cylinder(h = 2.5, d = 8, $fn = 16);
                }
    }

    // Four vertical mounting bosses (12 x 24.3 mm rotated spacing) suspending the flush MTF-01P
    // from the underside of the Level 2 side shelf.
    for (x = [-6.0, 6.0], y = [-12.15, 12.15])
        translate([sensor_pos[0] + x, sensor_pos[1] + y, sensor_pos[2] + 16.5])
            cylinder(h = (sbc_deck_z - 2.5) - (sensor_pos[2] + 16.5) + 0.8, d = 4.5, $fn = 16);

    // Level 3 flight-controller deck tied seamlessly into the six hexagonal corner ribs.
    translate([0, 0, fc_deck_z - 3]) {
        hull()
            for (x = [-17, 17], y = [-26, 26])
                translate([x, y, 0]) cylinder(h = 3, d = 8, $fn = 20);
        for (i = [0 : arm_count - 1])
            rotate([0, 0, i * 360 / arm_count])
                hull() {
                    translate([20, 0, 0]) cylinder(h = 3, d = 10, $fn = 16);
                    translate([54, 0, 0]) cylinder(h = 3, d = 10, $fn = 16);
                }
    }

    // Twin sculpted monocoque nose cheeks emerging from the flat -Y hex face around the micro FPV camera.
    for (side = [-1, 1]) {
        hull() {
            translate([side * 25.0, -54.5, camera_pos[2] - 4]) sphere(d = 5.0, $fn = 14);
            translate([side * 25.0, -54.5, camera_pos[2] + 4]) sphere(d = 5.0, $fn = 14);
            translate([side * 8.2, camera_pos[1] - 4.0, camera_pos[2] - 3.5]) sphere(d = 3.2, $fn = 14);
            translate([side * 8.2, camera_pos[1] - 4.0, camera_pos[2] + 3.5]) sphere(d = 3.2, $fn = 14);
        }
    }
}

// Smooth integrated landing leg descending from each arm underside (outside the regular hexagon)
// down to a flat pad on Z = 0, framing the underslung Tattu 4S 1800 mAh battery.
module monocoque_foot() {
    hull() {
        translate([foot_radius, 0, 0]) cylinder(h = 2, d = 12, $fn = 20);
        translate([foot_radius - 5, 0, 16]) scale([1.0, 0.9, 1.0]) sphere(d = 9, $fn = 16);
    }
    hull() {
        translate([foot_radius - 5, 0, 16]) scale([1.0, 0.9, 1.0]) sphere(d = 9, $fn = 16);
        translate([hex_radius + 2, 0, belly_z + 1.5]) cylinder(h = 1.5, d = 11, $fn = 16);
    }
}

// Sculpted monocoque dorsal arm fairing sitting flush atop the continuous flat Z = 32 mm undercarriage.
module monocoque_arm() {
    intersection() {
        union() {
            // Smooth root transition blending the hexagonal corner pillar into the arm spine.
            hull() {
                translate([hex_radius - 5, 0, belly_z + 8]) scale([0.75, 1.25, 1.0]) sphere(d = 17, $fn = 18);
                translate([hex_radius + 26, 0, belly_z + 4.5]) scale([0.85, 1.0, 0.72]) sphere(d = 12, $fn = 18);
            }
            // Tapered dorsal arm rib running out to the motor mount pod.
            hull() {
                translate([hex_radius + 26, 0, belly_z + 4.5]) scale([0.85, 1.0, 0.72]) sphere(d = 12, $fn = 18);
                translate([motor_radius - 13, 0, belly_z + arm_pod_thickness / 2])
                    scale([0.85, 1.0, 0.65]) sphere(d = 10, $fn = 18);
            }
            // Smooth flare into the circular motor mount pod (flat bottom on Z = belly_z).
            hull() {
                translate([motor_radius - 13, 0, belly_z + arm_pod_thickness / 2])
                    scale([0.85, 1.0, 0.65]) sphere(d = 10, $fn = 18);
                translate([motor_radius, 0, belly_z])
                    cylinder(h = arm_pod_thickness, d = arm_pod_diameter, $fn = 32);
            }
        }
        // Clip strictly at Z >= belly_z so the entire arm underside remains coplanar with the flat undercarriage.
        translate([-10, -arm_pod_diameter, belly_z])
            cube([motor_radius + arm_pod_diameter + 20, arm_pod_diameter * 2, 40]);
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

module fixed_components() {
    translate(battery_pos) battery_pack();
    translate(sensor_pos) rotate([0, 0, 90]) optical_flow_lidar();
    translate(ups_pos) ups_module();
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

module fixed_assembly() {
    printed_airframe();
    fixed_components();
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
