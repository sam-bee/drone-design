import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { basename, dirname, join, resolve } from 'node:path'

function readSpec(path) {
  try {
    return JSON.parse(readFileSync(path, 'utf8'))
  } catch (error) {
    throw new Error(`${path}: ${error.message}`)
  }
}

function object(value, label) {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new Error(`${label}: expected an object`)
  }
  return value
}

function fields(value, required, optional, label) {
  object(value, label)
  for (const key of required) {
    if (!Object.hasOwn(value, key)) throw new Error(`${label}: missing field ${key}`)
  }
  for (const key of Object.keys(value)) {
    if (!required.includes(key) && !optional.includes(key)) throw new Error(`${label}: unknown field ${key}`)
  }
}

function text(value, label) {
  if (typeof value !== 'string' || !value.trim()) throw new Error(`${label}: expected a non-empty string`)
  return value
}

function identifier(value, label) {
  if (!/^[A-Za-z_][A-Za-z0-9_-]*$/.test(text(value, label))) throw new Error(`${label}: invalid identifier`)
  return value
}

function number(value, label) {
  if (!Number.isFinite(value)) throw new Error(`${label}: expected a finite number`)
  return value
}

function vector(value, label, parameters = {}) {
  if (!Array.isArray(value) || value.length !== 3) throw new Error(`${label}: expected three coordinates`)
  return value.map(coord => {
    if (typeof coord === 'string') {
      if (!Object.hasOwn(parameters, coord)) throw new Error(`${label}: unknown dimension '${coord}'`)
      coord = parameters[coord]
    }
    return number(coord, label)
  })
}

function metres(coords) {
  return coords.map(mm => mm / 1000)
}

// Intrinsic XYZ rotation, matching the viewer's Euler order.
function rotate([x, y, z], degrees) {
  const [rx, ry, rz] = degrees.map(angle => angle * Math.PI / 180)
  const x1 = Math.cos(rz) * x - Math.sin(rz) * y
  const y1 = Math.sin(rz) * x + Math.cos(rz) * y
  const x2 = Math.cos(ry) * x1 + Math.sin(ry) * z
  const z2 = -Math.sin(ry) * x1 + Math.cos(ry) * z
  return [x2, Math.cos(rx) * y1 - Math.sin(rx) * z2, Math.sin(rx) * y1 + Math.cos(rx) * z2]
}

function renderMesh(script, parameters, staging, id) {
  const exported = join(staging, 'export.stl')
  const args = ['--hardwarnings', '--export-format', 'binstl', '-o', exported]
  for (const [key, value] of Object.entries(parameters)) {
    if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(key)) throw new Error(`${script}: invalid parameter ${key}`)
    args.push('-D', `${key}=${number(value, key)}`)
  }
  const run = spawnSync('openscad', [...args, script], { encoding: 'utf8' })
  if (run.error) throw run.error
  if (run.status !== 0 || /ERROR:|WARNING:/.test(run.stderr)) throw new Error(`${script}: ${run.stderr.trim()}`)

  const mesh = readFileSync(exported)
  rmSync(exported)
  const count = mesh.length >= 84 ? mesh.readUInt32LE(80) : 0
  if (!count || mesh.length !== 84 + count * 50) throw new Error(`${script}: expected a nonempty binary STL`)
  // Convert the nine vertex coordinates of each triangle to metres. Normals are unitless.
  for (let start = 96; start < mesh.length; start += 50) {
    for (let offset = start; offset < start + 36; offset += 4) {
      mesh.writeFloatLE(mesh.readFloatLE(offset) / 1000, offset)
    }
  }
  const digest = createHash('sha256').update(mesh).digest('hex').slice(0, 12)
  const path = `meshes/${id}-${digest}.stl`
  writeFileSync(join(staging, path), mesh)
  return path
}

function loadPart(path, staging, spec = readSpec(path)) {
  fields(spec, ['type', 'id', 'name', 'cad', 'parameters_mm'], ['anchors_mm'], path)
  if (spec.type !== 'part') throw new Error(`${path}: expected a part`)
  const id = identifier(spec.id, path)
  const name = text(spec.name, path)
  const parameters = object(spec.parameters_mm, 'parameters_mm')
  const anchors = new Map()
  const { anchors_mm = {} } = spec
  for (const [key, coords] of Object.entries(object(anchors_mm, 'anchors_mm'))) {
    anchors.set(key, vector(coords, key, parameters))
  }
  const script = resolve(dirname(path), text(spec.cad, path))
  return { name, anchors, mesh: renderMesh(script, parameters, staging, id) }
}

function anchor(part, key) {
  if (!part.anchors.has(key)) throw new Error(`unknown anchor '${key}' on ${part.name}`)
  return part.anchors.get(key)
}

function placement(instance, part, placed) {
  if (!Object.hasOwn(instance, 'attach')) {
    const { position_mm = [0, 0, 0], rotation_deg = [0, 0, 0] } = instance
    return { position: vector(position_mm, 'position_mm'), rotation: vector(rotation_deg, 'rotation_deg') }
  }
  if (Object.hasOwn(instance, 'position_mm')) throw new Error('choose either attach or position_mm')
  const { attach } = instance
  fields(attach, ['parent', 'anchor', 'own_anchor', 'gap_mm'], [], 'attach')
  const parent = placed.get(attach.parent)
  if (!parent) throw new Error(`attach.parent '${attach.parent}' must refer to an earlier instance`)
  const { rotation_deg = parent.rotation } = instance
  const rotation = vector(rotation_deg, 'rotation_deg')
  const target = [...anchor(parent.part, attach.anchor)]
  target[2] += number(attach.gap_mm, 'gap_mm')
  const offset = rotate(target, parent.rotation)
  const own = rotate(anchor(part, attach.own_anchor), rotation)
  return { position: parent.position.map((coord, i) => coord + offset[i] - own[i]), rotation }
}

function spinMetadata(spin) {
  fields(spin, ['axis', 'pivot_mm', 'speed_rad_s'], [], 'spin')
  const axis = vector(spin.axis, 'spin.axis')
  if (Math.abs(Math.hypot(...axis) - 1) > 1e-6) throw new Error('spin.axis: expected a unit vector')
  return { axis, pivot_m: metres(vector(spin.pivot_mm, 'pivot_mm')), speed_rad_s: number(spin.speed_rad_s, 'speed_rad_s') }
}

function compile(source, output) {
  const spec = readSpec(source)
  const name = text(spec.name, source)
  let instances
  if (spec.type === 'part') {
    instances = [{ id: spec.id, part: basename(source) }]
  } else {
    fields(spec, ['type', 'name', 'instances'], [], source)
    if (spec.type !== 'assembly' || !Array.isArray(spec.instances) || !spec.instances.length) {
      throw new Error(`${source}: expected a part or a nonempty assembly`)
    }
    instances = spec.instances
  }

  mkdirSync(output, { recursive: true })
  const staging = mkdtempSync(join(output, '.build-'))
  try {
    mkdirSync(join(staging, 'meshes'))
    const parts = new Map()
    const placed = new Map()
    let spinningId
    const nodes = instances.map((instance, i) => {
      const label = `${source}: instances[${i}]`
      fields(instance, ['id', 'part'], ['name', 'position_mm', 'rotation_deg', 'attach', 'spin'], label)
      const id = identifier(instance.id, label)
      if (placed.has(id)) throw new Error(`${label}: duplicate instance id '${id}'`)
      const path = resolve(dirname(source), text(instance.part, label))
      if (!parts.has(path)) parts.set(path, loadPart(path, staging, path === source ? spec : undefined))
      const part = parts.get(path)
      const { position, rotation } = placement(instance, part, placed)
      placed.set(id, { part, position, rotation })
      const { name = part.name } = instance
      const node = { id, name: text(name, label), mesh: part.mesh, position_m: metres(position), rotation_deg: rotation }
      if (Object.hasOwn(instance, 'spin')) {
        if (spinningId) throw new Error(`Remove spin from either '${spinningId}' or '${id}'`)
        node.spin = spinMetadata(instance.spin)
        spinningId = id
      }
      return node
    })

    writeFileSync(join(staging, 'model.json'), JSON.stringify({ name, nodes }, null, 2) + '\n')
    // Publish meshes before replacing the manifest, so readers always see a complete design.
    mkdirSync(join(output, 'meshes'), { recursive: true })
    for (const file of readdirSync(join(staging, 'meshes'))) {
      renameSync(join(staging, 'meshes', file), join(output, 'meshes', file))
    }
    renameSync(join(staging, 'model.json'), join(output, 'model.json'))
    console.log(`Compiled ${name} to ${join(output, 'model.json')}`)
  } finally {
    rmSync(staging, { recursive: true, force: true })
  }
}

try {
  const [source = 'formal/parts/cube.json', output = 'compiled'] = process.argv.slice(2)
  compile(resolve(source), resolve(output))
} catch (error) {
  console.error(`Design error: ${error.message}`)
  process.exitCode = 1
}
