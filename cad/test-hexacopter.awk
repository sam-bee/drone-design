function near(value, target, tolerance) {
    return value >= target - tolerance && value <= target + tolerance
}

BEGIN {
    pi = atan2(0, -1)
    motor_r = 161.544
    prop_r = 50.8
    outer_r = motor_r + prop_r
    inner_r = motor_r - prop_r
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

    # Look for the four exterior edges of the flight controller on Level 3 (Z = 69.5..83.5 mm).
    if (z >= 79.5 && z <= 83.7) {
        if (near(x, -20, 0.5) && near(y, 0, 29)) controller_left = 1
        if (near(x, 20, 0.5) && near(y, 0, 29)) controller_right = 1
        if (near(y, -30, 0.5) && near(x, 0, 19)) controller_front = 1
        if (near(y, 30, 0.5) && near(x, 0, 19)) controller_rear = 1
    }

    # Both fore/aft ends of the underslung 4S 3000 mAh battery pack (42 x 136 x 24 mm at [0, 0, 6]).
    if (near(x, 0, 21.2) && z >= 8 && z <= 28) {
        if (near(y, -68, 0.3)) pack_front = 1
        if (near(y, 68, 0.3)) pack_rear = 1
    }

    # Both ends of the MTF-01P optical flow & LiDAR module in the -X ventral pocket (rotated 90 deg at [-39, 0, 27]).
    if (near(x, -39, 10.6) && z >= 27 && z <= 44) {
        if (near(y, -16.6, 0.3)) sensor_front = 1
        if (near(y, 16.6, 0.3)) sensor_rear = 1
    }

    # Rear FrSky R-XSR receiver body (16 x 11 x 5.4 mm at [0, 35, 35]) and V-antenna tips.
    if (near(y, 35, 5.7) && z >= 35 && z <= 40.6) {
        if (near(x, -8, 0.3)) rx_left = 1
        if (near(x, 8, 0.3)) rx_right = 1
    }
    if (near(y, 71.5, 1.5) && near(z, 44, 1.5)) {
        if (near(x, -28, 1.5)) rx_ant_right = 1
        if (near(x, 28, 1.5)) rx_ant_left = 1
    }

    # Level 1 Walksnail Ascent Lite VTX board (30.5 x 30.5 x 3.5 mm at [0, 0, 35]) and rear 5.8 GHz antenna.
    if (z >= 35 && z <= 36.8) {
        if (near(x, -15.25, 0.3) && near(y, 0, 14)) vtx_left = 1
        if (near(x, 15.25, 0.3) && near(y, 0, 14)) vtx_right = 1
    }
    if (near(x, 0, 2.5) && near(y, 74, 2.5) && near(z, 65.5, 2.5)) {
        vtx_ant_tip = 1
    }

    # Front Walksnail Ascent Lite micro camera (14 x 12 x 15 mm at [0, -58, 39], lens front at Y = -73 mm).
    if (near(z, 39, 6.2) && y >= -67 && y <= -57.5) {
        if (near(x, -7, 0.3)) camera_left = 1
        if (near(x, 7, 0.3)) camera_right = 1
    }
    if (near(y, -73, 0.3) && near(x, 0, 6) && near(z, 39, 6)) {
        camera_lens = 1
    }

    # Level 2 Radxa ROCK 5C companion computer (56 x 85 x 17.5 mm at [0, 0, 47], rear I/O at Y = +44.5 mm).
    if (z >= 47 && z <= 48.8) {
        if (near(x, -28, 0.3) && near(y, 0, 40)) sbc_left = 1
        if (near(x, 28, 0.3) && near(y, 0, 40)) sbc_right = 1
        if (near(y, -42.5, 0.3) && near(x, 0, 26)) sbc_front = 1
    }
    if (near(y, 44.5, 0.3) && near(x, 0, 26) && z >= 59 && z <= 64.5) {
        sbc_rear_io = 1
    }

    # Points on all four sides of the top rim establish the navigation puck on Level 4 (Z = 91..107 mm).
    puck_radius = sqrt(x * x + y * y)
    if (z >= 103.5 && z <= 107.2 && puck_radius >= 27 && puck_radius <= 30.5) {
        if (x < -10) puck_left = 1
        if (x > 10) puck_right = 1
        if (y < -10) puck_front = 1
        if (y > 10) puck_rear = 1
    }

    for (i = 0; i < 6; i++) {
        dx = x - motor_r * direction_x[i]
        dy = y - motor_r * direction_y[i]
        m_radius = sqrt(dx * dx + dy * dy)
        if (z >= 40 && z <= 61 && m_radius >= 10.25 && m_radius <= 10.55) {
            motor_vertices[i]++
        }
        if (near(z, 49, 0.2) && m_radius >= 6 && m_radius <= 9.5) {
            motor_vent[i] = 1
        }

        dx = x - outer_r * direction_x[i]
        dy = y - outer_r * direction_y[i]
        if (z >= 49.8 && z <= 52.2 && dx * dx + dy * dy <= 2.25) {
            outer_tip[i] = 1
        }
        dx = x - inner_r * direction_x[i]
        dy = y - inner_r * direction_y[i]
        if (z >= 49.8 && z <= 52.2 && dx * dx + dy * dy <= 2.25) {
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
    if (min_x < -213.8 || min_x > -210.8 || max_x < 210.8 || max_x > 213.8) {
        print "Expected X extent close to -212.3 to 212.3 mm (~425 mm span), found", min_x, "to", max_x
        failed = 1
    }
    if (min_z < -0.05 || min_z > 0.05) {
        print "Expected the base at Z = 0 mm, found", min_z
        failed = 1
    }
    if (!controller_left || !controller_right || !controller_front || !controller_rear) {
        print "Expected the flight controller enclosure on Level 3"
        failed = 1
    }
    if (!pack_front || !pack_rear) {
        print "Expected the underslung 4S 3000 mAh battery pack beneath the belly"
        failed = 1
    }
    if (!sensor_front || !sensor_rear) {
        print "Expected the MTF-01P optical flow & LiDAR sensor in the -X ventral pocket"
        failed = 1
    }
    if (!rx_left || !rx_right || !rx_ant_left || !rx_ant_right) {
        print "Expected the FrSky R-XSR receiver and V-antennas at the rear (+Y)"
        failed = 1
    }
    if (!vtx_left || !vtx_right || !vtx_ant_tip) {
        print "Expected the Walksnail Ascent Lite VTX on Level 1 and 5.8 GHz rear antenna"
        failed = 1
    }
    if (!camera_left || !camera_right || !camera_lens) {
        print "Expected the Walksnail Ascent Lite micro FPV camera on the nose (-Y)"
        failed = 1
    }
    if (!sbc_left || !sbc_right || !sbc_front || !sbc_rear_io) {
        print "Expected the Radxa ROCK 5C companion computer on Level 2"
        failed = 1
    }
    if (!puck_left || !puck_right || !puck_front || !puck_rear) {
        print "Expected the navigation puck on Level 4"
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
