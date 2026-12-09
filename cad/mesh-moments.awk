# Compute closed-mesh volume (cm^3), geometric centroid (mm), and volume-averaged
# second moments about the CAD origin (mm^2) from an ASCII STL using exact
# tetrahedral integration (divergence theorem).
$1 == "vertex" {
    n++
    x[n] = $2 + 0
    y[n] = $3 + 0
    z[n] = $4 + 0
    if (n == 3) {
        v6 = x[1] * (y[2] * z[3] - y[3] * z[2]) \
           - y[1] * (x[2] * z[3] - x[3] * z[2]) \
           + z[1] * (x[2] * y[3] - x[3] * y[2])
        sx = x[1] + x[2] + x[3]
        sy = y[1] + y[2] + y[3]
        sz = z[1] + z[2] + z[3]
        vol6 += v6
        cx += v6 * sx
        cy += v6 * sy
        cz += v6 * sz
        mxx += v6 * (sx * sx + x[1] * x[1] + x[2] * x[2] + x[3] * x[3])
        myy += v6 * (sy * sy + y[1] * y[1] + y[2] * y[2] + y[3] * y[3])
        mzz += v6 * (sz * sz + z[1] * z[1] + z[2] * z[2] + z[3] * z[3])
        mxy += v6 * (sx * sy + x[1] * y[1] + x[2] * y[2] + x[3] * y[3])
        mxz += v6 * (sx * sz + x[1] * z[1] + x[2] * z[2] + x[3] * z[3])
        myz += v6 * (sy * sz + y[1] * z[1] + y[2] * z[2] + y[3] * z[3])
        n = 0
    }
}

END {
    if (vol6 <= 0) {
        print "Expected positive closed mesh volume for " part ", got " (vol6 / 6000) > "/dev/stderr"
        exit 1
    }
    # Integral(a*b dV) = m_ab / 120, V = vol6 / 6, so Integral(a*b dV) / V = m_ab / (20 * vol6).
    d2 = 20.0 * vol6
    printf "moments\t%s\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\t%.6f\n",
        part, vol6 / 6000.0, cx / (4.0 * vol6), cy / (4.0 * vol6), cz / (4.0 * vol6),
        mxx / d2, myy / d2, mzz / d2, mxy / d2, mxz / d2, myz / d2
}
