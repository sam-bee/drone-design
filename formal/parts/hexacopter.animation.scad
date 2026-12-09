// Export the moving and fixed parts using the assembly's own dimensions.
include <hexacopter.scad>

animation_export = true;
export_part = "body";
rotor_names = ["Left", "Rear left", "Rear right", "Right", "Front right", "Front left"];

// Sea-level static quadratic propeller model (T = kT * omega^2, Q = kQ * omega^2)
// scaled from the modelled propeller diameter with C_T = 0.10, C_P = 0.045.
air_density_kg_m3 = 1.225;
propeller_ct = 0.10;
propeller_cp = 0.045;
propeller_diameter_m = propeller_diameter / 1000;
rotor_thrust_coeff = propeller_ct * air_density_kg_m3 * pow(propeller_diameter_m, 4) / pow(2 * PI, 2);
rotor_torque_coeff = propeller_cp * air_density_kg_m3 * pow(propeller_diameter_m, 5) / pow(2 * PI, 3);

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
                 ",\"thrustCoeffNPerRadS2\":", rotor_thrust_coeff,
                 ",\"torqueCoeffNmPerRadS2\":", rotor_torque_coeff,
                 "}", i < arm_count - 1 ? "," : ""));
    }
    echo("]");
}
