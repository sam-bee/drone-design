# Combine mass metadata and per-part mesh moments into compiled/model.mass.json.
BEGIN {
    FS = "\t"
    gravity = 9.81
    part_count = 0
}

function escape_json(s) {
    gsub(/\\/, "\\\\", s)
    gsub(/"/, "\\\"", s)
    return s
}

function round_zero(v) {
    return (v > -0.0005 && v < 0.0005) ? 0.0 : v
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

$1 == "moments" {
    m_vol[$2] = $3 + 0
    m_cx[$2] = $4 + 0
    m_cy[$2] = $5 + 0
    m_cz[$2] = $6 + 0
    m_seen[$2] = 1
}

END {
    if (part_count == 0) {
        print "No mass components defined." > "/dev/stderr"
        exit 1
    }

    total_mass = 0
    mx = 0; my = 0; mz = 0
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
    }

    if (total_mass <= 0) {
        print "Total mass must be positive." > "/dev/stderr"
        exit 1
    }

    cgx = round_zero(mx / total_mass)
    cgy = round_zero(my / total_mass)
    cgz = round_zero(mz / total_mass)
    weight_n = (total_mass / 1000.0) * gravity

    printf "{\n"
    printf "  \"gravityMps2\": %.4f,\n", gravity
    printf "  \"totalMassG\": %.3f,\n", total_mass
    printf "  \"weightN\": %.4f,\n", weight_n
    printf "  \"centerOfGravityMm\": [%.3f, %.3f, %.3f],\n", cgx, cgy, cgz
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
