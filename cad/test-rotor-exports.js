const fs = require('fs')

function check(condition, message) {
  if (!condition) throw new Error(message)
}

function binaryVertices(file) {
  const data = fs.readFileSync(file)
  const triangles = data.readUInt32LE(80)
  check(data.length === 84 + triangles * 50, `${file} is not a valid binary STL`)
  const vertices = []
  for (let offset = 84; offset < data.length; offset += 50) {
    for (let vertex = 0; vertex < 3; vertex++) {
      const start = offset + 12 + vertex * 12
      vertices.push([data.readFloatLE(start), data.readFloatLE(start + 4), data.readFloatLE(start + 8)])
    }
  }
  return vertices
}

function nearPoint(vertices, expected, tolerance = 0.02) {
  return vertices.some(point => point.every((value, axis) => Math.abs(value - expected[axis]) < tolerance))
}

const metadata = JSON.parse(fs.readFileSync('compiled/model.rotors.json', 'utf8'))
const body = binaryVertices(`compiled/${metadata.body}`)
const components = metadata.components ? binaryVertices(`compiled/${metadata.components}`) : []
const rotor = binaryVertices(`compiled/${metadata.rotor}`)
const complete = [...fs.readFileSync('compiled/model.stl', 'utf8').matchAll(
  /vertex\s+([^\s]+)\s+([^\s]+)\s+([^\s]+)/g
)].map(match => match.slice(1).map(Number))

const expected = [
  ['Left', 0, 'CCW'],
  ['Rear left', 60, 'CW'],
  ['Rear right', 120, 'CCW'],
  ['Right', 180, 'CW'],
  ['Front right', 240, 'CCW'],
  ['Front left', 300, 'CW']
]
check(metadata.rotors.length === expected.length, 'Expected six rotors')
const sections = [
  { radius: 12, trailingY: -4.7, leadingY: 3.6, angle: 34.0 },
  { radius: 24, trailingY: -5.4, leadingY: 2.8, angle: 18.6 },
  { radius: 40, trailingY: -4.1, leadingY: 2.4, angle: 11.4 }
]
for (const section of sections) {
  const trailing = rotor.find(([x, y]) => Math.abs(x - section.radius) < 0.01 &&
    Math.abs(y - section.trailingY) < 0.01)
  const leading = rotor.find(([x, y]) => Math.abs(x - section.radius) < 0.01 &&
    Math.abs(y - section.leadingY) < 0.01)
  check(trailing && leading, `Missing blade section at ${section.radius} mm`)
  const angle = Math.atan2(leading[2] - trailing[2], leading[1] - trailing[1]) * 180 / Math.PI
  check(Math.abs(angle - section.angle) < 0.15,
    `Incorrect signed pitch at ${section.radius} mm: ${angle} degrees`)
  section.trailing = trailing
  section.leading = leading
}
check(nearPoint(rotor, [50.8, 0, 1.1]), 'The rotor mesh should extend 50.8 mm (2 in radius) from its pivot')

for (const [index, [name, angle, direction]] of expected.entries()) {
  const entry = metadata.rotors[index]
  const radians = angle * Math.PI / 180
  const pivot = [161.544 * Math.cos(radians), 161.544 * Math.sin(radians), 56]
  check(entry.name === name && entry.angleDeg === angle && entry.direction === direction,
    `Unexpected rotor configuration at ${name}`)
  check(entry.mirrorY === (direction === 'CW'), `Unexpected blade orientation at ${name}`)
  check(entry.pivot.every((value, axis) => Math.abs(value - pivot[axis]) < 0.01),
    `Unexpected pivot at ${name}`)
  const expectedKt = 0.10 * 1.225 * (0.1016 ** 4) / ((2 * Math.PI) ** 2)
  const expectedKq = 0.045 * 1.225 * (0.1016 ** 5) / ((2 * Math.PI) ** 3)
  check(Number.isFinite(entry.thrustCoeffNPerRadS2) &&
    Math.abs(entry.thrustCoeffNPerRadS2 - expectedKt) / expectedKt < 1e-3,
    `Unexpected thrust coefficient at ${name}: ${entry.thrustCoeffNPerRadS2}`)
  check(Number.isFinite(entry.torqueCoeffNmPerRadS2) &&
    Math.abs(entry.torqueCoeffNmPerRadS2 - expectedKq) / expectedKq < 1e-3,
    `Unexpected torque coefficient at ${name}: ${entry.torqueCoeffNmPerRadS2}`)

  const transform = ([x, y, z], opposite = false) => {
    const sign = opposite ? -1 : 1
    const localX = sign * x
    const localY = sign * y * (entry.mirrorY ? -1 : 1)
    return [
      pivot[0] + localX * Math.cos(radians) - localY * Math.sin(radians),
      pivot[1] + localX * Math.sin(radians) + localY * Math.cos(radians),
      pivot[2] + z
    ]
  }

  const tip = transform([50.8, 0, 1.1])
  check(nearPoint(complete, tip), `The full model is missing the outer tip at ${name}`)
  check(!nearPoint(body, tip), `The fixed body contains a rotating blade at ${name}`)
  check(!nearPoint(components, tip), `The fixed components mesh contains a rotating blade at ${name}`)

  for (const section of sections) {
    for (const opposite of [false, true]) {
      const leading = transform(section.leading, opposite)
      const trailing = transform(section.trailing, opposite)
      check(nearPoint(complete, leading) && nearPoint(complete, trailing),
        `Blade pitch or handedness does not match the manifest at ${name}, ${section.radius} mm`)
    }
  }
}

console.log('Rotor export checks passed.')
