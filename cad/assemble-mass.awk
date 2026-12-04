# Combine mass metadata, per-part mesh moments (volume, centroid, second moments),
# and contact geometry into compiled/model.mass.json.
BEGIN {
    FS = "\t"
    gravity = 9.81
    part_count = 0
    contact_count = 0
}

function escape_json(s) {
    gsub(/\\/, "\\\\", s)
    gsub(/"/, "\\\"", s)
    return s
}

function round_zero(v) {
    return (v > -0.0005 && v < 0.0005) ? 0.0 : v
}

function round_zero_inertia(v) {
    return (v > -1e-12 && v < 1e-12) ? 0.0 : v
}

$1 == "gravity" {
    gravity = $2 + 0
}

$1 == "airframe" {
    airframe_id = $2
    airframe_name = $3
    airframe_material = $4
    airframe_mat_density = $5 + 0
    airframe_fill = $6 + 0
    part_count++
    p_kind[part_count] = "airframe"
    p_id[part_count] = $2
    p_name[part_count] = $3
}

$1 == "part" {
    part_count++
    p_kind[part_count] = "fixed"
    p_id[part_count] = $2
    p_name[part_count] = $3
    p_qty[part_count] = $4 + 0
    p_unit[part_count] = $5 + 0
    p_basis[part_count] = $6
}

$1 == "contact" {
    contact_count++
    ct_x[contact_count] = $2 + 0
    ct_y[contact_count] = $3 + 0
    ct_z[contact_count] = $4 + 0
}

$1 == "moments" {
    m_vol[$2] = $3 + 0
    m_cx[$2] = $4 + 0
    m_cy[$2] = $5 + 0
    m_cz[$2] = $6 + 0
    m_xx[$2] = $7 + 0
    m_yy[$2] = $8 + 0
    m_zz[$2] = $9 + 0
    m_xy[$2] = $10 + 0
    m_xz[$2] = $11 + 0
    m_yz[$2] = $12 + 0
    m_seen[$2] = 1
}

END {
    if (part_count == 0) {
        print "No mass components defined." > "/dev/stderr"
        exit 1
    }

    total_mass = 0
    mx = 0; my = 0; mz = 0
    sxx = 0; syy = 0; szz = 0; sxy = 0; sxz = 0; syz = 0
    airframe_eff_density = airframe_mat_density * airframe_fill

    for (i = 1; i <= part_count; i++) {
        id = p_id[i]
        if (!m_seen[id]) {
            print "Missing mesh moments for part: " id > "/dev/stderr"
            exit 1
        }
        if (p_kind[i] == "airframe") {
            p_qty[i] = 1
            p_mass[i] = m_vol[id] * airframe_eff_density
            p_unit[i] = p_mass[i]
            p_basis[i] = sprintf("Computed from CAD volume (%.2f cm^3) at %.3f g/cm^3 (%s, %.0f%% fill)",
                                 m_vol[id], airframe_eff_density, airframe_material, airframe_fill * 100.0)
            airframe_vol = m_vol[id]
            airframe_mass = p_mass[i]
            airframe_cx = m_cx[id]
            airframe_cy = m_cy[id]
            airframe_cz = m_cz[id]
        } else {
            p_mass[i] = p_qty[i] * p_unit[i]
        }
        total_mass += p_mass[i]
        mx += p_mass[i] * m_cx[id]
        my += p_mass[i] * m_cy[id]
        mz += p_mass[i] * m_cz[id]

        # Mass-weighted second moments about the CAD origin in kg*m^2 (g*mm^2 * 1e-9).
        mk = p_mass[i] * 1e-9
        sxx += mk * m_xx[id]
        syy += mk * m_yy[id]
        szz += mk * m_zz[id]
        sxy += mk * m_xy[id]
        sxz += mk * m_xz[id]
        syz += mk * m_yz[id]
    }

    if (total_mass <= 0) {
        print "Total mass must be positive." > "/dev/stderr"
        exit 1
    }

    cgx_raw = mx / total_mass
    cgy_raw = my / total_mass
    cgz_raw = mz / total_mass
    cgx = round_zero(cgx_raw)
    cgy = round_zero(cgy_raw)
    cgz = round_zero(cgz_raw)
    total_mass_kg = total_mass / 1000.0
    weight_n = total_mass_kg * gravity

    # Shift second moments from CAD origin to assembled CG (parallel-axis theorem).
    cgx_m = cgx_raw / 1000.0
    cgy_m = cgy_raw / 1000.0
    cgz_m = cgz_raw / 1000.0
    cxx = sxx - total_mass_kg * cgx_m * cgx_m
    cyy = syy - total_mass_kg * cgy_m * cgy_m
    czz = szz - total_mass_kg * cgz_m * cgz_m
    cxy = sxy - total_mass_kg * cgx_m * cgy_m
    cxz = sxz - total_mass_kg * cgx_m * cgz_m
    cyz = syz - total_mass_kg * cgy_m * cgz_m

    ixx = round_zero_inertia(cyy + czz)
    iyy = round_zero_inertia(cxx + czz)
    izz = round_zero_inertia(cxx + cyy)
    ixy = round_zero_inertia(-cxy)
    ixz = round_zero_inertia(-cxz)
    iyz = round_zero_inertia(-cyz)

    printf "{\n"
    printf "  \"gravityMps2\": %.4f,\n", gravity
    printf "  \"totalMassG\": %.3f,\n", total_mass
    printf "  \"weightN\": %.4f,\n", weight_n
    printf "  \"centerOfGravityMm\": [%.3f, %.3f, %.3f],\n", cgx, cgy, cgz
    printf "  \"inertiaTensorKgM2\": [\n"
    printf "    [%.9f, %.9f, %.9f],\n", ixx, ixy, ixz
    printf "    [%.9f, %.9f, %.9f],\n", ixy, iyy, iyz
    printf "    [%.9f, %.9f, %.9f]\n", ixz, iyz, izz
    printf "  ],\n"
    if (contact_count > 0) {
        printf "  \"contactPointsMm\": [\n"
        for (i = 1; i <= contact_count; i++) {
            printf "    [%.3f, %.3f, %.3f]%s\n",
                round_zero(ct_x[i]), round_zero(ct_y[i]), round_zero(ct_z[i]),
                (i < contact_count ? "," : "")
        }
        printf "  ],\n"
    }
    if (airframe_id != "") {
        printf "  \"airframe\": {\n"
        printf "    \"material\": \"%s\",\n", escape_json(airframe_material)
        printf "    \"materialDensityGPerCm3\": %.4f,\n", airframe_mat_density
        printf "    \"fillFraction\": %.4f,\n", airframe_fill
        printf "    \"effectiveDensityGPerCm3\": %.4f,\n", airframe_eff_density
        printf "    \"volumeCm3\": %.3f,\n", airframe_vol
        printf "    \"massG\": %.3f,\n", airframe_mass
        printf "    \"centerOfGravityMm\": [%.3f, %.3f, %.3f]\n",
            round_zero(airframe_cx), round_zero(airframe_cy), round_zero(airframe_cz)
        printf "  },\n"
    }
    printf "  \"components\": [\n"
    for (i = 1; i <= part_count; i++) {
        id = p_id[i]
        printf "    {\n"
        printf "      \"id\": \"%s\",\n", escape_json(id)
        printf "      \"name\": \"%s\",\n", escape_json(p_name[i])
        printf "      \"quantity\": %d,\n", p_qty[i]
        printf "      \"unitMassG\": %.3f,\n", p_unit[i]
        printf "      \"massG\": %.3f,\n", p_mass[i]
        printf "      \"centerOfGravityMm\": [%.3f, %.3f, %.3f],\n",
            round_zero(m_cx[id]), round_zero(m_cy[id]), round_zero(m_cz[id])
        printf "      \"basis\": \"%s\"\n", escape_json(p_basis[i])
        printf "    }%s\n", (i < part_count ? "," : "")
    }
    printf "  ]\n"
    printf "}\n"
}
