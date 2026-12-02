function near(value, target, tolerance) {
    return value >= target - tolerance && value <= target + tolerance
}

BEGIN {
    pi = atan2(0, -1)
    for (i = 0; i < 6; i++) {
        angle = i * pi / 3
        direction_x[i] = cos(angle)
        direction_y[i] = sin(angle)
    }
}

$1 == "vertex" {
    x = $2
    y = $3
    z = $4
    if (vertices == 0 || x < min_x) min_x = x
    if (vertices == 0 || x > max_x) max_x = x
    if (vertices == 0 || z < min_z) min_z = z
    vertices++

    # Look for the four exterior edges of the controller above its supports.
    if (z >= 48 && z <= 52.2) {
        if (near(x, -20, 0.5) && near(y, 0, 29)) controller_left = 1
        if (near(x, 20, 0.5) && near(y, 0, 29)) controller_right = 1
        if (near(y, -30, 0.5) && near(x, 0, 19)) controller_front = 1
        if (near(y, 30, 0.5) && near(x, 0, 19)) controller_rear = 1
    }

    # Both ends of the pack core are visible above its tray.
    if (near(y, -46, 13.1) && z >= 27 && z <= 45) {
        if (near(x, -31, 0.3)) pack_left = 1
        if (near(x, 31, 0.3)) pack_right = 1
    }

    # Points on all four sides of the top rim establish the puck's size and position.
    puck_radius = sqrt(x * x + (y - 46) * (y - 46))
    if (z >= 68.5 && z <= 72.2 && puck_radius >= 27 && puck_radius <= 30.5) {
        if (x < -10) puck_left = 1
        if (x > 10) puck_right = 1
        if (y < 36) puck_front = 1
        if (y > 56) puck_rear = 1
    }

    for (i = 0; i < 6; i++) {
        dx = x - 120 * direction_x[i]
        dy = y - 120 * direction_y[i]
        motor_radius = sqrt(dx * dx + dy * dy)
        if (z >= 30 && z <= 51 && motor_radius >= 10.25 && motor_radius <= 10.55) {
            motor_vertices[i]++
        }
        if (near(z, 39, 0.2) && motor_radius >= 6 && motor_radius <= 9.5) {
            motor_vent[i] = 1
        }

        dx = x - 165 * direction_x[i]
        dy = y - 165 * direction_y[i]
        if (z >= 39.8 && z <= 42.2 && dx * dx + dy * dy <= 2.25) {
            outer_tip[i] = 1
        }
        dx = x - 75 * direction_x[i]
        dy = y - 75 * direction_y[i]
        if (z >= 39.8 && z <= 42.2 && dx * dx + dy * dy <= 2.25) {
            inner_tip[i] = 1
        }
    }
}

END {
    if (vertices == 0) {
        print "The STL contains no vertices."
        exit 1
    }

    failed = 0
    if (min_x < -166.5 || min_x > -163.5 || max_x < 163.5 || max_x > 166.5) {
        print "Expected X extent close to -165 to 165 mm, found", min_x, "to", max_x
        failed = 1
    }
    if (min_z < -0.05 || min_z > 0.05) {
        print "Expected the base at Z = 0 mm, found", min_z
        failed = 1
    }
    if (!controller_left || !controller_right || !controller_front || !controller_rear) {
        print "Expected the flight controller enclosure above the body"
        failed = 1
    }
    if (!pack_left || !pack_right) {
        print "Expected the battery pack on the nose tray"
        failed = 1
    }
    if (!puck_left || !puck_right || !puck_front || !puck_rear) {
        print "Expected the navigation puck on the tail mast"
        failed = 1
    }
    for (i = 0; i < 6; i++) {
        if (motor_vertices[i] < 6) {
            print "Expected a motor at position", i + 1
            failed = 1
        }
        if (!motor_vent[i]) {
            print "Expected a vented motor bell at position", i + 1
            failed = 1
        }
        if (!outer_tip[i] || !inner_tip[i]) {
            print "Expected both propeller tips at position", i + 1
            failed = 1
        }
    }
    if (failed) exit 1
    print "Hexacopter geometry checks passed."
}
