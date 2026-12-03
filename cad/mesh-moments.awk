# Compute closed-mesh volume (cm^3) and geometric centroid (mm) from an ASCII STL
# using the divergence theorem (signed tetrahedra anchored at the origin).
$1 == "vertex" {
    n++
    x[n] = $2 + 0
    y[n] = $3 + 0
    z[n] = $4 + 0
    if (n == 3) {
        v6 = x[1] * (y[2] * z[3] - y[3] * z[2]) \
           - y[1] * (x[2] * z[3] - x[3] * z[2]) \
           + z[1] * (x[2] * y[3] - x[3] * y[2])
        vol6 += v6
        cx += v6 * (x[1] + x[2] + x[3])
        cy += v6 * (y[1] + y[2] + y[3])
        cz += v6 * (z[1] + z[2] + z[3])
        n = 0
    }
}

END {
    if (vol6 <= 0) {
        print "Expected positive closed mesh volume for " part ", got " (vol6 / 6000) > "/dev/stderr"
        exit 1
    }
    printf "moments\t%s\t%.6f\t%.6f\t%.6f\t%.6f\n",
        part, vol6 / 6000.0, cx / (4.0 * vol6), cy / (4.0 * vol6), cz / (4.0 * vol6)
}
