$fn = 64;

assert(span_mm > hub_diameter_mm && hub_diameter_mm > bore_diameter_mm && bore_diameter_mm > 0,
       "Rotor span, hub diameter and bore diameter must decrease and be positive.");
assert(chord_mm > 0 && pitch_mm > 0 && thickness_mm > 0, "Chord, pitch and hub thickness must be positive.");
assert(hub_diameter_mm < 0.20 * span_mm, "The hub must fit inside the first outboard blade station.");

// NACA 2412: 2% camber at 40% chord and 12% thickness. Offset the surfaces
// normal to the camber line. x runs from the nose (0) to the trailing edge (1).
// Source: NASA TM X-3284, https://ntrs.nasa.gov/citations/19760003945
function foil_point(x, side) = let(
    scale = x < 0.4 ? 0.4 : 0.6,
    camber = 0.02 * (1 - pow((0.4 - x) / scale, 2)),
    slope = atan(0.04 * (0.4 - x) / pow(scale, 2)),
    half_t = 0.60 * (0.2969*sqrt(x) - 0.1260*x - 0.3516*pow(x,2)
                     + 0.2843*pow(x,3) - 0.1015*pow(x,4))
) [x - side * half_t * sin(slope), camber + side * half_t * cos(slope)];

samples = 18;
function chord_position(i) = (1 - cos(180 * i / samples)) / 2;
profile = concat(
    [for (i = [0:samples]) foil_point(chord_position(i), 1)],
    [for (i = [samples:-1:1]) foil_point(chord_position(i), -1)]
);

// Each station gives radius (mm), chord / reference chord and sweep / reference chord.
function blade_stations(radius) = [
    [0.35 * hub_diameter_mm, 0.18,  0],
    [0.20 * radius,          0.65,  0.04],
    [0.35 * radius,          0.92,  0.08],
    [0.55 * radius,          1.00,  0.06],
    [0.75 * radius,          0.86, -0.03],
    [0.90 * radius,          0.62, -0.13],
    [0.97 * radius,          0.30, -0.11]
];

function section(station) = let(
    r = station[0], chord = station[1] * chord_mm, sweep = station[2] * chord_mm,
    beta = atan(pitch_mm / (2 * PI * r)),
    // The +X blade advances toward +Y. Rotate its nose upward about the radial axis.
    yz = [for (p = profile) let(y = 0.25 - p[0], z = p[1])
          [sweep + chord * (y*cos(beta) - z*sin(beta)), chord * (y*sin(beta) + z*cos(beta))]],
    bottom = min([for (p = yz) p[1]])
) [for (p = yz) [r, p[0], p[1] - bottom + 0.15 * thickness_mm]];

module blade() {
    radius = span_mm / 2;
    stations = blade_stations(radius);
    n = len(profile);
    rings = len(stations);
    tip = rings * n;
    points = concat([for (s = stations) each section(s)], [[radius, 0, thickness_mm * 0.3]]);
    // Triangulate each pair of rings. Twisted sections make the side quads nonplanar.
    faces = concat(
        [[for (i = [0:n-1]) i]],
        [for (s = [0:rings-2], i = [0:n-1])
         let(a = s*n + i, b = s*n + (i+1)%n)
         each [[a, a+n, b+n], [a, b+n, b]]],
        [for (i = [0:n-1]) [(rings-1)*n + i, tip, (rings-1)*n + (i+1)%n]]
    );
    polyhedron(points = points, faces = faces, convexity = 6);
}

difference() {
    union() {
        cylinder(d = hub_diameter_mm, h = thickness_mm);
        blade();
        rotate([0, 0, 180]) blade();
    }
    translate([0, 0, -1]) cylinder(d = bore_diameter_mm, h = thickness_mm + 2 * chord_mm + 2);
}
