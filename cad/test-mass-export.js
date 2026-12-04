const { execFileSync } = require('child_process')
const fs = require('fs')

function check(condition, message) {
  if (!condition) throw new Error(message)
}

function near(actual, expected, tolerance, label) {
  check(Math.abs(actual - expected) <= tolerance,
    `${label}: got ${actual}, expected ${expected} (±${tolerance})`)
}

// Verify exact tetrahedral inertia integration on an off-centre cuboid
// [x0, x1] x [y0, y1] x [z0, z1] (mm) with known analytic volume, CG, and inertia.
{
  const x0 = 10, x1 = 50, y0 = -20, y1 = 40, z0 = 5, z1 = 25
  const verts = [
    [x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0],
    [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1],
  ]
  const tris = [
    [0, 2, 1], [0, 3, 2], [4, 5, 6], [4, 6, 7],
    [0, 1, 5], [0, 5, 4], [2, 3, 7], [2, 7, 6],
    [1, 2, 6], [1, 6, 5], [3, 0, 4], [3, 4, 7],
  ]
  const stl = ['solid box', ...tris.flatMap(([a, b, c]) => [
    'facet normal 0 0 0', 'outer loop',
    ...[a, b, c].map(i => `vertex ${verts[i].join(' ')}`),
    'endloop', 'endfacet',
  ]), 'endsolid box'].join('\n') + '\n'

  const moments = execFileSync('awk', ['-v', 'part=box', '-f', 'cad/mesh-moments.awk'], { input: stl, encoding: 'utf8' })
  const tsv = `gravity\t9.81\npart\tbox\tBox\t1\t1000\ttest\n${moments}`
  const boxMass = JSON.parse(execFileSync('awk', ['-f', 'cad/assemble-mass.awk'], { input: tsv, encoding: 'utf8' }))
  const lx = (x1 - x0) / 1000, ly = (y1 - y0) / 1000, lz = (z1 - z0) / 1000
  const m = 1.0
  near(boxMass.centerOfGravityMm[0], (x0 + x1) / 2, 1e-3, 'analytic box CG X')
  near(boxMass.centerOfGravityMm[1], (y0 + y1) / 2, 1e-3, 'analytic box CG Y')
  near(boxMass.centerOfGravityMm[2], (z0 + z1) / 2, 1e-3, 'analytic box CG Z')
  near(boxMass.inertiaTensorKgM2[0][0], m * (ly * ly + lz * lz) / 12, 1e-8, 'analytic box Ixx')
  near(boxMass.inertiaTensorKgM2[1][1], m * (lx * lx + lz * lz) / 12, 1e-8, 'analytic box Iyy')
  near(boxMass.inertiaTensorKgM2[2][2], m * (lx * lx + ly * ly) / 12, 1e-8, 'analytic box Izz')
  near(boxMass.inertiaTensorKgM2[0][1], 0, 1e-8, 'analytic box Ixy')
  near(boxMass.inertiaTensorKgM2[0][2], 0, 1e-8, 'analytic box Ixz')
  near(boxMass.inertiaTensorKgM2[1][2], 0, 1e-8, 'analytic box Iyz')
}

const mass = JSON.parse(fs.readFileSync('compiled/model.mass.json', 'utf8'))

check(Array.isArray(mass.components) && mass.components.length === 12,
  `Expected 12 mass components, got ${mass.components?.length}`)
near(mass.gravityMps2, 9.81, 1e-4, 'gravityMps2')

// Check PETG-CF printed airframe calculation.
check(mass.airframe && typeof mass.airframe === 'object', 'Missing airframe properties')
near(mass.airframe.materialDensityGPerCm3, 1.29, 1e-4, 'airframe material density')
near(mass.airframe.fillFraction, 0.5, 1e-4, 'airframe fill fraction')
near(mass.airframe.effectiveDensityGPerCm3, 0.645, 1e-4, 'airframe effective density')
check(mass.airframe.volumeCm3 > 140 && mass.airframe.volumeCm3 < 260,
  `Unexpected airframe volume: ${mass.airframe.volumeCm3} cm^3`)
near(mass.airframe.massG, mass.airframe.volumeCm3 * mass.airframe.effectiveDensityGPerCm3, 0.05,
  'airframe mass = volume * effective density')

// Check component sum, weight in newtons, and mass-weighted centre of gravity.
let sumMass = 0
let mx = 0, my = 0, mz = 0
for (const component of mass.components) {
  check(component.massG > 0, `Component ${component.name} must have positive mass`)
  near(component.massG, component.quantity * component.unitMassG, 0.02, `${component.id} total mass`)
  sumMass += component.massG
  mx += component.massG * component.centerOfGravityMm[0]
  my += component.massG * component.centerOfGravityMm[1]
  mz += component.massG * component.centerOfGravityMm[2]
}

near(mass.totalMassG, sumMass, 0.02, 'totalMassG')
near(mass.weightN, (mass.totalMassG / 1000) * mass.gravityMps2, 0.002, 'weightN')
near(mass.centerOfGravityMm[0], mx / sumMass, 0.02, 'CG X')
near(mass.centerOfGravityMm[1], my / sumMass, 0.02, 'CG Y')
near(mass.centerOfGravityMm[2], mz / sumMass, 0.02, 'CG Z')

// Physical sanity checks: central multi-floor component stacking keeps CG balanced
// near the XY origin while Z sits inside the monocoque electronics envelope.
check(Math.abs(mass.centerOfGravityMm[0]) < 2, `CG X should be near centre, got ${mass.centerOfGravityMm[0]}`)
check(Math.abs(mass.centerOfGravityMm[1]) < 2, `CG Y should be near centre, got ${mass.centerOfGravityMm[1]}`)
check(mass.centerOfGravityMm[2] > 20 && mass.centerOfGravityMm[2] < 60,
  `CG Z should lie within the body/electronics envelope, got ${mass.centerOfGravityMm[2]}`)

// Check 3x3 inertia tensor symmetry, positive-definiteness, triangle inequalities, and physical scale.
const I = mass.inertiaTensorKgM2
check(Array.isArray(I) && I.length === 3 && I.every(row => Array.isArray(row) && row.length === 3 && row.every(Number.isFinite)),
  'Missing or invalid 3x3 inertiaTensorKgM2')
near(I[0][1], I[1][0], 1e-12, 'Ixy symmetry')
near(I[0][2], I[2][0], 1e-12, 'Ixz symmetry')
near(I[1][2], I[2][1], 1e-12, 'Iyz symmetry')
const det2 = I[0][0] * I[1][1] - I[0][1] * I[1][0]
const det3 =
  I[0][0] * (I[1][1] * I[2][2] - I[1][2] * I[2][1]) -
  I[0][1] * (I[1][0] * I[2][2] - I[1][2] * I[2][0]) +
  I[0][2] * (I[1][0] * I[2][1] - I[1][1] * I[2][0])
check(I[0][0] > 0 && det2 > 0 && det3 > 0, `Inertia tensor is not positive definite (det=${det3})`)
check(I[0][0] + I[1][1] > I[2][2] && I[1][1] + I[2][2] > I[0][0] && I[2][2] + I[0][0] > I[1][1],
  'Inertia tensor violates triangle inequalities')
check(I[0][0] > I[1][1], `Expected pitch inertia Ixx (${I[0][0]}) > roll inertia Iyy (${I[1][1]})`)
check(I[2][2] > I[0][0] && I[2][2] < 0.01, `Unexpected yaw inertia Izz: ${I[2][2]}`)
check(Math.abs(I[0][1]) < 1e-4 && Math.abs(I[0][2]) < 1e-4 && Math.abs(I[1][2]) < 1e-4,
  `Expected small off-diagonal products of inertia for symmetric layout, got [${I[0][1]}, ${I[0][2]}, ${I[1][2]}]`)

// Check exported contact points: six landing feet on Z = 0 enclosing the resting CG in XY.
check(Array.isArray(mass.contactPointsMm) && mass.contactPointsMm.length >= 6,
  'Expected exported contactPointsMm')
const feet = mass.contactPointsMm.filter(pt => Math.abs(pt[2]) < 1e-3)
check(feet.length === 6, `Expected 6 ground landing feet on Z = 0, got ${feet.length}`)
const minFootX = Math.min(...feet.map(p => p[0])), maxFootX = Math.max(...feet.map(p => p[0]))
const minFootY = Math.min(...feet.map(p => p[1])), maxFootY = Math.max(...feet.map(p => p[1]))
check(mass.centerOfGravityMm[0] > minFootX && mass.centerOfGravityMm[0] < maxFootX &&
      mass.centerOfGravityMm[1] > minFootY && mass.centerOfGravityMm[1] < maxFootY,
  'Resting CG falls outside the six landing-foot support polygon')

console.log(
  `Mass, CG and inertia checks passed (${mass.totalMassG.toFixed(1)} g, ${mass.weightN.toFixed(2)} N, ` +
  `I=[${(I[0][0] * 1e3).toFixed(3)}, ${(I[1][1] * 1e3).toFixed(3)}, ${(I[2][2] * 1e3).toFixed(3)}]e-3 kg·m²).`
)
