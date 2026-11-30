import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import test from 'node:test'

function readJson(path) {
  return JSON.parse(readFileSync(path, 'utf8'))
}

function fixture(t) {
  const work = mkdtempSync(join(tmpdir(), 'cad-'))
  t.after(() => rmSync(work, { recursive: true, force: true }))
  const formal = join(work, 'formal')
  cpSync('formal', formal, { recursive: true })
  const output = join(work, 'compiled')
  const manifest = join(output, 'model.json')
  function compile(source, expectedError) {
    const run = spawnSync(process.execPath, ['cad/compile.mjs', join(formal, source), output], { encoding: 'utf8' })
    if (run.error) throw run.error
    if (expectedError) {
      assert.equal(run.status, 1)
      assert.match(run.stderr, expectedError)
    } else {
      assert.equal(run.status, 0, run.stderr)
    }
    return readJson(manifest).nodes
  }
  function edit(source, update) {
    const path = join(formal, source)
    const spec = readJson(path)
    update(spec)
    writeFileSync(path, JSON.stringify(spec))
  }
  function vertices(part) {
    const mesh = readFileSync(join(output, part.mesh))
    const count = mesh.readUInt32LE(80)
    const points = []
    for (let i = 0; i < count; i++) {
      for (let vertex = 0; vertex < 3; vertex++) {
        const start = 96 + 50 * i + 12 * vertex
        points.push([0, 4, 8].map(offset => mesh.readFloatLE(start + offset)))
      }
    }
    return points
  }
  return { compile, edit, vertices, manifest }
}

function close(actual, expected) {
  assert.ok(Math.abs(actual - expected) < 1e-7, `expected ${actual} to be within 1e-7 of ${expected}`)
}

test('cube is one stationary 20 mm part resting on the XY plane', t => {
  const { compile, vertices } = fixture(t)
  const nodes = compile('parts/cube.json')
  assert.equal(nodes.length, 1)
  const [cube] = nodes
  assert.equal(cube.id, 'cube')
  assert.deepEqual(cube.position_m, [0, 0, 0])
  assert.deepEqual(cube.rotation_deg, [0, 0, 0])
  assert.ok(!Object.hasOwn(cube, 'spin'))
  const points = vertices(cube)
  assert.equal(points.length, 36)
  for (let axis = 0; axis < 3; axis++) {
    const values = points.map(point => point[axis])
    close(Math.min(...values), axis === 2 ? 0 : -0.01)
    close(Math.max(...values), axis === 2 ? 0.02 : 0.01)
  }
})

test('shaft clearance follows base dimensions and mount rotation', t => {
  const { compile, edit, vertices } = fixture(t)
  edit('parts/mount.json', spec => { spec.parameters_mm.base_height_mm = 12 })
  edit('rotor-bench.json', spec => {
    Object.assign(spec.instances[0], { position_mm: [10, 20, 30], rotation_deg: [90, 0, 0] })
  })
  const [mount, rotor] = compile('rotor-bench.json')
  assert.deepEqual(rotor.rotation_deg, [90, 0, 0])
  rotor.position_m.forEach((value, i) => close(value, [0.01, 0.006, 0.03][i]))
  const points = vertices(mount)
  const base = points.filter(([x, y]) => x*x + y*y > 0.01**2)
  close(Math.max(...base.map(point => point[2])), 0.012)
  close(Math.max(...points.map(point => point[2])), 0.017)
  assert.deepEqual(rotor.spin, { axis: [0, 0, 1], pivot_m: [0, 0, 0], speed_rad_s: 1 })
})

test('standalone and repeated parts use the same local mesh in metres', t => {
  const { compile, edit, vertices } = fixture(t)
  const [rotor] = compile('parts/rotor.json')
  assert.deepEqual(rotor.position_m, [0, 0, 0])
  const points = vertices(rotor)
  const x = points.map(point => point[0])
  close(Math.max(...x) - Math.min(...x), 0.08)
  close(Math.max(...points.map(point => point[2])), 0.002)
  edit('rotor-bench.json', spec => {
    spec.instances.push({ id: 'spare', part: 'parts/rotor.json', position_mm: [100, 0, 0] })
  })
  const [, attached, spare] = compile('rotor-bench.json')
  assert.equal(attached.mesh, spare.mesh)
  assert.deepEqual(spare.position_m, [0.1, 0, 0])
  assert.ok(!Object.hasOwn(spare, 'spin'))
})

test('invalid attachments and duplicate spin definitions preserve the last published model', t => {
  const { compile, edit, manifest } = fixture(t)
  const source = 'rotor-bench.json'
  compile(source)
  const previous = readFileSync(manifest)
  edit(source, spec => { spec.instances[1].attach.anchor = 'missing_shaft' })
  compile(source, /unknown anchor 'missing_shaft'/)
  assert.deepEqual(readFileSync(manifest), previous)
  edit(source, spec => {
    spec.instances[1].attach.anchor = 'shaft_seat'
    spec.instances[0].spin = spec.instances[1].spin
  })
  compile(source, /Remove spin from either 'mount' or 'rotor'/)
  assert.deepEqual(readFileSync(manifest), previous)
})
