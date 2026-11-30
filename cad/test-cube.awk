# The cube has eight corners, centred on X and Y with its base on Z = 0 mm.
$1 == "vertex" {
    x = $2
    y = $3
    z = $4
    if ((x != -10 && x != 10) || (y != -10 && y != 10) || (z != 0 && z != 20)) {
        print "Unexpected cube vertex:", x, y, z
        exit 1
    }
    corners[x, y, z] = 1
}
END {
    if (length(corners) != 8) {
        print "Expected eight cube corners, found", length(corners)
        exit 1
    }
}
