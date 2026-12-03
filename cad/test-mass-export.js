const fs = require('fs')

function check(condition, message) {
  if (!condition) throw new Error(message)
}

function near(actual, expected, tolerance, label) {
  check(Math.abs(actual - expected) <= tolerance,
    `${label}: got ${actual}, expected ${expected} (±${tolerance})`)
}

const mass = JSON.parse(fs.readFileSync('compiled/model.mass.json', 'utf8'))

check(Array.isArray(mass.components) && mass.components.length === 6,
  `Expected 6 mass components, got ${mass.components?.length}`)
near(mass.gravityMps2, 9.81, 1e-4, 'gravityMps2')

// Check PETG-CF printed airframe calculation.
check(mass.airframe && typeof mass.airframe === 'object', 'Missing airframe properties')
near(mass.airframe.materialDensityGPerCm3, 1.29, 1e-4, 'airframe material density')
near(mass.airframe.fillFraction, 0.5, 1e-4, 'airframe fill fraction')
near(mass.airframe.effectiveDensityGPerCm3, 0.645, 1e-4, 'airframe effective density')
check(mass.airframe.volumeCm3 > 100 && mass.airframe.volumeCm3 < 160,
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

// Physical sanity checks: the 94 g nose battery pulls CG toward -Y, X stays near centre,
// and Z sits inside the airframe/electronics stack.
check(Math.abs(mass.centerOfGravityMm[0]) < 2, `CG X should be near centre, got ${mass.centerOfGravityMm[0]}`)
check(mass.centerOfGravityMm[1] < -4 && mass.centerOfGravityMm[1] > -15,
  `CG Y should sit forward toward -Y nose, got ${mass.centerOfGravityMm[1]}`)
check(mass.centerOfGravityMm[2] > 20 && mass.centerOfGravityMm[2] < 45,
  `CG Z should lie within the body/electronics envelope, got ${mass.centerOfGravityMm[2]}`)

console.log(`Mass and CG checks passed (${mass.totalMassG.toFixed(1)} g, ${mass.weightN.toFixed(2)} N, CG=[${mass.centerOfGravityMm.join(', ')}] mm).`)
