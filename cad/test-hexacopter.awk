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

    for (i = 0; i < 6; i++) {
        dx = x - 120 * direction_x[i]
        dy = y - 120 * direction_y[i]
        motor_radius = sqrt(dx * dx + dy * dy)
        if (z >= 30 && z <= 51 && motor_radius >= 10.25 && motor_radius <= 10.55) {
            motor_vertices[i]++
        }

        dx = x - 165 * direction_x[i]
        dy = y - 165 * direction_y[i]
        if (z >= 52 && z <= 56 && dx * dx + dy * dy <= 2.25) {
            outer_tip[i] = 1
        }
        dx = x - 75 * direction_x[i]
        dy = y - 75 * direction_y[i]
        if (z >= 52 && z <= 56 && dx * dx + dy * dy <= 2.25) {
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
    for (i = 0; i < 6; i++) {
        if (motor_vertices[i] < 6) {
            print "Expected a motor at position", i + 1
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
