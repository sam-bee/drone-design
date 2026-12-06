use <battery.scad>
use <cuav.scad>
use <mtf01p.scad>
use <power.scad>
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

// Reference packaging envelope, propeller pitch, and internal-battery hub layout (mm).
// James owns the mechanical airframe design; this shell records packaging & space requirements.
hex_radius = 66;                                    // Regular-hexagon central hub circumradius (~114.3 mm across flats)
belly_z = 18;                                       // Continuous flat undercarriage plane (18 mm ground clearance for MTF-01P)
lower_deck_z = 21;                                  // Internal hub floor (3 mm unbroken flat undercarriage plate)
battery_bay_height = 27;                            // Clear internal battery enclosure height (1 mm pad + 25 mm LiPo + 1 mm gap)
battery_bay_width = 39;                             // Clear internal battery enclosure width (36 mm pack + 1.5 mm slide play/side)
battery_wall_t = 2;                                 // Protective battery enclosure side walls & separator roof thickness
electronics_deck_z = lower_deck_z + battery_bay_height + battery_wall_t; // 50 mm upper electronics bay floor
electronics_bay_height = 31;                        // Clear upper electronics bay height (2 mm foam + 14 mm FC + 15 mm wiring)
hub_internal_height = battery_bay_height + battery_wall_t + electronics_bay_height; // 60 mm total internal hub height
hub_ceiling_z = lower_deck_z + hub_internal_height; // 81 mm internal hub ceiling
hub_roof_thickness = 3.5;                           // Upper crown roof thickness supporting the GNSS puck
upper_deck_z = hub_ceiling_z + hub_roof_thickness;  // 84.5 mm GNSS crown top
arm_pod_diameter = 22;                              // Clears 12x12 mm M2 bolt pattern and 20.8 mm bell
arm_pod_thickness = 6;
motor_base_z = belly_z + arm_pod_thickness;         // 24 mm (directly atop the flat Z = 18 mm undercarriage)
propeller_base_z = motor_base_z + bell_height + 1;  // 42 mm
propeller_pitch = 50.8;                             // Provisional 2 in geometric pitch
foot_radius = 78;                                   // Integrated landing pad ring radius

battery_pos = [0, 0, lower_deck_z + 1];             // Internal Tattu 4S 1800 mAh 75C (106x36x25 mm) on 1 mm floor liner
sensor_pos = [-38.5, 0, belly_z];                   // Flush with flat Z = 18 mm hex underside, 360 deg unobstructed FOV
fc_pos = [4, -20, electronics_deck_z + 2];          // CUAV V5 Nano rotated +90 deg CCW (USB/SD facing -Y) on 2 mm foam pad
fc_yaw_deg = 90;                                    // AHRS_ORIENTATION = Yaw90 / SENS_BOARD_ROT = ROTATION_YAW_90
pdb_pos = [0, 22, electronics_deck_z + 2.5];        // Matek PDB-HEX (49x40x6 mm) on 2.5 mm M3 standoffs above battery deck
vtx_pos = [0, 22, electronics_deck_z + 14.5];       // Walksnail Ascent Lite VTX on 14.5 mm stack standoffs (6 mm wire gap over PDB)
bec_pos = [32.5, 22, electronics_deck_z];           // Micro 9 V / 3 A VTX BEC beside PDB on electronics deck
rx_pos = [0, 50.5, electronics_deck_z];             // Rear electronics deck: FrSky R-XSR above battery mouth, whips exiting +Y
camera_pos = [0, -57, electronics_deck_z + 18.5];   // Upper front flat hex face (-Y): Walksnail micro camera (clear of USB/battery)
puck_pos = [0, 0, upper_deck_z];                    // External crown top: CUAV NEO V2 GNSS puck (unobstructed sky view)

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

// Lateral through-pillar slots (2.7 x 12.0 mm, Z = 35.2..47.2 mm) piercing both rear corner pillars
// and battery-enclosure side walls flush behind the battery tail (Y = 52.8..55.5 mm), cleanly above
// the rear arm roots (<= 33.5 mm), for a 10 mm Velcro battery-retaining cable tie.
module battery_strap_slots() {
    for (side = [-1, 1])
        translate([side * 30.0, 54.15, lower_deck_z + 20.2])
            rotate([0, 90, 0])
                hull()
                    for (dz = [-4.65, 4.65])
                        translate([dz, 0, 0]) cylinder(h = 26.0, d = 2.7, center = true, $fn = 14);
}

// Two-zone regular-hexagon reference hub rising from the continuous flat Z = 18 mm undercarriage:
//   - Lower dedicated internal battery enclosure: 27 mm clear height (Z = 21..48 mm, rear +Y slide-in bay)
//   - Protective 2 mm enclosure roof / electronics floor (Z = 48..50 mm)
//   - Upper single-level electronics bay: 31 mm clear height (Z = 50..81 mm)
// Total clear internal hub height = 60.0 mm (Z = 21..81 mm); external GNSS crown top at Z = 84.5 mm.
module monocoque_core() {
    difference() {
        union() {
            // Single continuous unbroken flat undercarriage plate spanning the regular hexagon and all six arms.
            translate([0, 0, belly_z])
                linear_extrude(height = lower_deck_z - belly_z)
                    undercarriage_2d();

            // Regular-hexagon central hub rising from Z = 18 mm with bevelled upper shoulder into Z = 84.5 mm crown.
            hull() { loft_slice(hex_radius, belly_z, 0, 6); loft_slice(hex_radius + 1, belly_z + 8, 2, 6); }
            hull() { loft_slice(hex_radius + 1, belly_z + 8, 2, 6); loft_slice(hex_radius + 1, hub_ceiling_z - 2, 3, 6); }
            hull() { loft_slice(hex_radius + 1, hub_ceiling_z - 2, 3, 6); loft_slice(62, upper_deck_z - 0.2, 6, 6); }
        }

        // Hollow central hub cavity with 60.0 mm total internal height (Z = 21.0..81.0 mm)
        // preserving full hexagonal width across both the lower battery bay and upper electronics bay.
        hull() { loft_slice(59.5, lower_deck_z, 2, 6); loft_slice(60.0, hub_ceiling_z - 2.5, 3, 6); }
        hull() { loft_slice(60.0, hub_ceiling_z - 2.5, 3, 6); loft_slice(57.5, hub_ceiling_z - 0.2, 4, 6); }

        // Six wide upper arched openings on the six flat hexagonal faces (Z = 50..76 mm) for electronics airflow,
        // USB/SD access (-Y), rear antenna/power exits (+Y), and motor ESC wire routing.
        for (i = [0 : arm_count - 1])
            rotate([0, 0, i * 360 / arm_count + 30])
                translate([55, 0, 0])
                    hull() {
                        translate([0, -18, electronics_deck_z + 6]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0,  18, electronics_deck_z + 6]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0, -16, hub_ceiling_z - 11]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                        translate([0,  16, hub_ceiling_z - 11]) rotate([0, 90, 0]) cylinder(h = 34, d = 12, center = true, $fn = 20);
                    }

        // Four angled lower side vents (Z = 25..44 mm) for battery cooling and visibility into the lower bay.
        for (angle = [30, 150, 210, 330])
            rotate([0, 0, angle])
                translate([55, 0, 0])
                    hull() {
                        translate([0, -12, lower_deck_z + 7]) rotate([0, 90, 0]) cylinder(h = 34, d = 8, center = true, $fn = 16);
                        translate([0,  12, lower_deck_z + 7]) rotate([0, 90, 0]) cylinder(h = 34, d = 8, center = true, $fn = 16);
                        translate([0, -12, electronics_deck_z - 8]) rotate([0, 90, 0]) cylinder(h = 34, d = 8, center = true, $fn = 16);
                        translate([0,  12, electronics_deck_z - 8]) rotate([0, 90, 0]) cylinder(h = 34, d = 8, center = true, $fn = 16);
                    }

        // Dedicated internal lower battery bay tunnel (39 mm wide x 27 mm tall, Z = 21..48 mm)
        // carved from the solid front crash-stop bulkhead (Y = -54 mm) straight out the rear (+Y) mouth,
        // allowing the 106 x 36 x 25 mm Tattu 4S pack to slide in/out without disturbing upper electronics.
        translate([0, 6.0, lower_deck_z + battery_bay_height / 2])
            cube([battery_bay_width, 120.0, battery_bay_height], center = true);

        // Paired lateral slots through the adjacent rear pillars for a Velcro battery-retaining cable tie.
        battery_strap_slots();

        // Flush ventral cutout in the flat hexagonal undercarriage for the downward MTF-01P (rotated 90 deg).
        translate([sensor_pos[0], sensor_pos[1], belly_z + 1.5])
            cube([21.6, 34.0, 5.0], center = true);
    }

    // Dedicated internal battery enclosure: twin 2 mm side walls (inner 39 mm, outer 43 mm) from the
    // integrated front crash-stop wall (Y = -55 mm) to the rear +Y insertion mouth (Y = +57 mm),
    // slotted at the rear to match the adjacent pillar Velcro tie slots, plus a 1 mm anti-slip floor liner.
    difference() {
        for (side = [-1, 1])
            translate([side * (battery_bay_width / 2 + battery_wall_t / 2), 1.0, lower_deck_z + battery_bay_height / 2])
                cube([battery_wall_t, 112.0, battery_bay_height + 1.0], center = true);
        battery_strap_slots();
    }
    translate([0, 0, lower_deck_z + 0.4])
        cube([34.0, 88.0, 1.2], center = true);

    // Protective 2 mm battery-enclosure roof & upper electronics floor (Z = 48..50 mm) spanning the hex hub
    // and extending cleanly to the rear (+Y) battery mouth so the enclosure is fully roofed and supports the R-XSR.
    difference() {
        union() {
            translate([0, 0, electronics_deck_z - battery_wall_t])
                linear_extrude(height = battery_wall_t)
                    offset(r = 2, $fn = 24) circle(r = 60.0, $fn = 6);
            translate([0, 1.0, electronics_deck_z - battery_wall_t / 2])
                cube([battery_bay_width + 2 * battery_wall_t, 112.0, battery_wall_t], center = true);
        }
        // -X wiring slot outside the battery enclosure for the MTF-01P 4-pin SH1.0 UART cable up to the FC.
        translate([-36.0, -20.0, electronics_deck_z - battery_wall_t / 2])
            cube([12.0, 8.0, battery_wall_t + 1.0], center = true);
        // +X wiring slot outside the battery enclosure for ESC / auxiliary harness routing.
        translate([34.0, 3.0, electronics_deck_z - battery_wall_t / 2])
            cube([10.0, 6.0, battery_wall_t + 1.0], center = true);
    }

    // 2.0 mm anti-vibration foam isolation pad directly atop the Z = 50 mm electronics floor for the CUAV V5 Nano.
    translate([fc_pos[0], fc_pos[1], electronics_deck_z + 1.0])
        cube([54.0, 34.0, 2.2], center = true);

    // Four shared 30.5 x 30.5 mm M3 stack standoffs rising from the Z = 50 mm electronics floor,
    // carrying the Matek PDB-HEX at Z = 52.5 mm and a slim open-centre VTX adapter plate at Z = 64.5 mm.
    for (x = [-15.25, 15.25], y = [-15.25, 15.25])
        translate([pdb_pos[0] + x, pdb_pos[1] + y, electronics_deck_z - 0.5])
            cylinder(h = vtx_pos[2] - electronics_deck_z + 0.5, d = 4.6, $fn = 16);
    translate([vtx_pos[0], vtx_pos[1], vtx_pos[2] - 1.5])
        difference() {
            hull()
                for (x = [-15.25, 15.25], y = [-15.25, 15.25])
                    translate([x, y, 0]) cylinder(h = 1.6, d = 6.0, $fn = 16);
            // Open centre cutout for airflow and ESC/XT60 wire clearance above the PDB.
            translate([0, 0, -0.2]) cube([21.0, 21.0, 2.2], center = true);
        }

    // Slim cantilevered clamp tab from the -X hex corner pillar securing the flush MTF-01P (Z = 34.8 mm)
    // via its four M2.5 through-holes (12 x 24.3 mm rotated spacing).
    translate([0, 0, sensor_pos[2] + 16.6])
        hull() {
            translate([-54.5, -12.15, 0]) cylinder(h = 2.4, d = 6.0, $fn = 16);
            translate([-54.5,  12.15, 0]) cylinder(h = 2.4, d = 6.0, $fn = 16);
            translate([sensor_pos[0] + 6.0, -12.15, 0]) cylinder(h = 2.4, d = 5.5, $fn = 16);
            translate([sensor_pos[0] + 6.0,  12.15, 0]) cylinder(h = 2.4, d = 5.5, $fn = 16);
        }

    // Twin sculpted nose cheeks emerging from the upper front (-Y) hex face around the micro FPV camera.
    for (side = [-1, 1]) {
        hull() {
            translate([side * 25.0, -54.5, camera_pos[2] - 4]) sphere(d = 5.0, $fn = 14);
            translate([side * 25.0, -54.5, camera_pos[2] + 4]) sphere(d = 5.0, $fn = 14);
            translate([side * 8.2, camera_pos[1] - 4.0, camera_pos[2] - 3.5]) sphere(d = 3.2, $fn = 14);
            translate([side * 8.2, camera_pos[1] - 4.0, camera_pos[2] + 3.5]) sphere(d = 3.2, $fn = 14);
        }
    }
}

// Short integrated landing leg descending from each arm underside (outside the regular hexagon)
// down to a flat pad on Z = 0, giving 18 mm ground clearance for the downward MTF-01P sensor.
module monocoque_foot() {
    hull() {
        translate([foot_radius, 0, 0]) cylinder(h = 2, d = 12, $fn = 20);
        translate([foot_radius - 4, 0, belly_z / 2]) scale([1.0, 0.9, 1.0]) sphere(d = 9, $fn = 16);
    }
    hull() {
        translate([foot_radius - 4, 0, belly_z / 2]) scale([1.0, 0.9, 1.0]) sphere(d = 9, $fn = 16);
        translate([hex_radius + 2, 0, belly_z + 1.5]) cylinder(h = 1.5, d = 11, $fn = 16);
    }
}

// Sculpted monocoque dorsal arm fairing sitting flush atop the continuous flat Z = 18 mm undercarriage.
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
    translate(pdb_pos) pdb_hex();
    translate(bec_pos) vtx_bec();
    translate(rx_pos) rc_receiver();
    translate(vtx_pos) walksnail_vtx();
    translate(camera_pos) walksnail_camera();
    translate(fc_pos) rotate([0, 0, fc_yaw_deg]) flight_controller();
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
