// Export individual component groups and mass metadata using the assembly's own dimensions.
include <hexacopter.scad>

animation_export = true;
export_part = "metadata";

gravity_mps2 = 9.81;
airframe_material = "PETG-CF";
airframe_material_density_g_cm3 = 1.29;
airframe_fill_fraction = 0.5;

if (export_part == "metadata") {
    echo(str("gravity\t", gravity_mps2));
    echo(str("airframe\tairframe\t3D-printed airframe\t", airframe_material, "\t",
             airframe_material_density_g_cm3, "\t", airframe_fill_fraction));
    echo(str("part\tmotors\tMotors (EMAX RS1606-3300KV)\t", arm_count, "\t15.8\tEMAX specification (excluding wires)"));
    echo(str("part\tpropellers\tPropellers (101.6 mm / 4 in 2-blade)\t", arm_count, "\t2.0\tEstimated for 4-inch polycarbonate propellers with M5 nut"));
    echo("part\tfc\tFlight controller (CUAV V5 Nano)\t1\t50.0\tCUAV specification");
    echo("part\tpuck\tNavigation puck (CUAV NEO V2)\t1\t33.0\tCUAV specification");
    echo("part\tbattery\tBattery pack (Tattu 4S 1800 mAh 75C)\t1\t202.0\tTattu 4S 1800 mAh 75C specification (106x36x25 mm)");
    echo("part\tups\t5 V UPS (Tattu 3S 450 mAh + Pololu 5398 + D24V90F5)\t1\t50.2\tTattu 3S 450 mAh 75C (42.0 g) + Pololu D24V90F5 (4.8 g) + Pololu 5398 (1.4 g) + ~2.0 g tape/leads");
    echo("part\tsensor\tOptical flow & LiDAR (MicoAir MTF-01P)\t1\t8.0\tMicoAir specification");
    echo("part\trx\tRC receiver (FrSky R-XSR)\t1\t1.5\tFrSky specification");
    echo("part\tvtx\tDigital VTX & antenna (Walksnail Ascent Lite)\t1\t7.0\tCaddx VTX board (6.0 g) plus estimated 5.8 GHz IPEX-1 antenna (~1.0 g)");
    echo("part\tcamera\tFPV camera (Walksnail Ascent Lite)\t1\t2.5\tEstimated share of ~9.5 g Walksnail Ascent Lite Kit (14x12x15 mm micro camera)");
    echo("part\tsbc\tCompanion computer (Radxa ROCK 5C)\t1\t48.0\tProvisional bare-board estimate for 85x56 mm RK3588S2 SBC (excluding heatsink)");
    // Contact points (mm) derived from the airframe's own geometry: six landing-foot pads
    // on Z = 0, four underslung battery bottom corners, six flat motor pod undersides,
    // six motor shaft tips, and the top of the navigation puck crown.
    for (i = [0 : arm_count - 1]) {
        angle = i * 360 / arm_count;
        echo(str("contact\t", foot_radius * cos(angle), "\t", foot_radius * sin(angle), "\t0"));
        echo(str("contact\t", motor_radius * cos(angle), "\t", motor_radius * sin(angle), "\t", belly_z));
        echo(str("contact\t", motor_radius * cos(angle), "\t", motor_radius * sin(angle), "\t", motor_base_z + motor_height));
    }
    for (x = [-18, 18], y = [-53, 53])
        echo(str("contact\t", battery_pos[0] + x, "\t", battery_pos[1] + y, "\t", battery_pos[2]));
    echo(str("contact\t", puck_pos[0], "\t", puck_pos[1], "\t", puck_pos[2] + puck_height));
} else if (export_part == "airframe") {
    printed_airframe();
} else if (export_part == "motors") {
    for (i = [0 : arm_count - 1])
        rotate([0, 0, i * 360 / arm_count])
            translate([motor_radius, 0, motor_base_z]) {
                motor_stator();
                motor_rotor();
            }
} else if (export_part == "propellers") {
    for (i = [0 : arm_count - 1])
        rotate([0, 0, i * 360 / arm_count])
            translate([motor_radius, 0, propeller_base_z])
                if (i % 2 == 1)
                    mirror([0, 1, 0]) propeller();
                else
                    propeller();
} else if (export_part == "fc") {
    translate(fc_pos) flight_controller();
} else if (export_part == "puck") {
    translate(puck_pos) navigation_puck();
} else if (export_part == "battery") {
    translate(battery_pos) battery_pack();
} else if (export_part == "ups") {
    translate(ups_pos) ups_module();
} else if (export_part == "sensor") {
    translate(sensor_pos) rotate([0, 0, 90]) optical_flow_lidar();
} else if (export_part == "rx") {
    translate(rx_pos) rc_receiver();
} else if (export_part == "vtx") {
    translate(vtx_pos) walksnail_vtx();
} else if (export_part == "camera") {
    translate(camera_pos) walksnail_camera();
} else if (export_part == "sbc") {
    translate(sbc_pos) rock_5c();
}
