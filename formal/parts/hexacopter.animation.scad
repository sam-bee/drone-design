// Export the moving and fixed parts using the assembly's own dimensions.
include <hexacopter.scad>

animation_export = true;
export_part = "body";
rotor_names = ["Left", "Rear left", "Rear right", "Right", "Front right", "Front left"];

if (export_part == "body") {
    printed_airframe();
} else if (export_part == "components") {
    fixed_components();
} else if (export_part == "rotor") {
    rotor();
} else if (export_part == "metadata") {
    echo("[");
    for (i = [0 : arm_count - 1]) {
        angle = i * 360 / arm_count;
        echo(str("{\"name\":\"", rotor_names[i], "\",\"pivot\":[",
                 motor_radius * cos(angle), ",", motor_radius * sin(angle), ",", propeller_base_z,
                 "],\"angleDeg\":", angle, ",\"direction\":\"",
                 i % 2 == 0 ? "CCW" : "CW", "\",\"mirrorY\":", i % 2 == 1 ? "true" : "false",
                 "}", i < arm_count - 1 ? "," : ""));
    }
    echo("]");
}
