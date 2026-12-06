import { BufferGeometry, Matrix4, Mesh, Object3D, Vector3 } from 'three'

type BvhNode = {
  minX: number; minY: number; minZ: number
  maxX: number; maxY: number; maxZ: number
  left: number
  right: number
  count: number
}

type GeometryBvh = {
  tris: Float32Array
  order: Uint32Array
  nodes: BvhNode[]
}

const LEAF_SIZE = 8

function buildGeometryBvh(geometry: BufferGeometry): GeometryBvh | undefined {
  const position = geometry.getAttribute('position')
  if (!position) return undefined
  const index = geometry.getIndex()
  const triCount = Math.floor((index ? index.count : position.count) / 3)
  if (triCount === 0) return undefined

  // Store each triangle as [ax, ay, az, e1x, e1y, e1z, e2x, e2y, e2z] for allocation-free queries.
  const tris = new Float32Array(triCount * 9)
  const centroids = new Float32Array(triCount * 3)
  const order = new Uint32Array(triCount)

  for (let i = 0; i < triCount; i++) {
    order[i] = i
    const i0 = index ? index.getX(i * 3) : i * 3
    const i1 = index ? index.getX(i * 3 + 1) : i * 3 + 1
    const i2 = index ? index.getX(i * 3 + 2) : i * 3 + 2

    const ax = position.getX(i0), ay = position.getY(i0), az = position.getZ(i0)
    const bx = position.getX(i1), by = position.getY(i1), bz = position.getZ(i1)
    const cx = position.getX(i2), cy = position.getY(i2), cz = position.getZ(i2)

    const base = i * 9
    tris[base] = ax
    tris[base + 1] = ay
    tris[base + 2] = az
    tris[base + 3] = bx - ax
    tris[base + 4] = by - ay
    tris[base + 5] = bz - az
    tris[base + 6] = cx - ax
    tris[base + 7] = cy - ay
    tris[base + 8] = cz - az

    const cBase = i * 3
    centroids[cBase] = (ax + bx + cx) / 3
    centroids[cBase + 1] = (ay + by + cy) / 3
    centroids[cBase + 2] = (az + bz + cz) / 3
  }

  const nodes: BvhNode[] = []

  function build(start: number, end: number, depth: number): number {
    let minX = Infinity, minY = Infinity, minZ = Infinity
    let maxX = -Infinity, maxY = -Infinity, maxZ = -Infinity
    let cMinX = Infinity, cMinY = Infinity, cMinZ = Infinity
    let cMaxX = -Infinity, cMaxY = -Infinity, cMaxZ = -Infinity

    for (let i = start; i < end; i++) {
      const tri = order[i]
      const base = tri * 9
      const ax = tris[base], ay = tris[base + 1], az = tris[base + 2]
      const bx = ax + tris[base + 3], by = ay + tris[base + 4], bz = az + tris[base + 5]
      const cx = ax + tris[base + 6], cy = ay + tris[base + 7], cz = az + tris[base + 8]

      if (ax < minX) minX = ax; if (ax > maxX) maxX = ax
      if (bx < minX) minX = bx; if (bx > maxX) maxX = bx
      if (cx < minX) minX = cx; if (cx > maxX) maxX = cx
      if (ay < minY) minY = ay; if (ay > maxY) maxY = ay
      if (by < minY) minY = by; if (by > maxY) maxY = by
      if (cy < minY) minY = cy; if (cy > maxY) maxY = cy
      if (az < minZ) minZ = az; if (az > maxZ) maxZ = az
      if (bz < minZ) minZ = bz; if (bz > maxZ) maxZ = bz
      if (cz < minZ) minZ = cz; if (cz > maxZ) maxZ = cz

      const cBase = tri * 3
      const mx = centroids[cBase], my = centroids[cBase + 1], mz = centroids[cBase + 2]
      if (mx < cMinX) cMinX = mx; if (mx > cMaxX) cMaxX = mx
      if (my < cMinY) cMinY = my; if (my > cMaxY) cMaxY = my
      if (mz < cMinZ) cMinZ = mz; if (mz > cMaxZ) cMaxZ = mz
    }

    const nodeIndex = nodes.length
    const count = end - start
    const extentX = cMaxX - cMinX
    const extentY = cMaxY - cMinY
    const extentZ = cMaxZ - cMinZ
    const maxExtent = Math.max(extentX, extentY, extentZ)

    if (count <= LEAF_SIZE || maxExtent < 1e-6 || depth >= 30) {
      nodes.push({ minX, minY, minZ, maxX, maxY, maxZ, left: start, right: 0, count })
      return nodeIndex
    }

    const axis = extentX >= extentY && extentX >= extentZ ? 0 : extentY >= extentZ ? 1 : 2
    const split = axis === 0 ? (cMinX + cMaxX) * 0.5
      : axis === 1 ? (cMinY + cMaxY) * 0.5
      : (cMinZ + cMaxZ) * 0.5

    let mid = start
    for (let i = start; i < end; i++) {
      if (centroids[order[i] * 3 + axis] < split) {
        const tmp = order[i]
        order[i] = order[mid]
        order[mid] = tmp
        mid++
      }
    }
    if (mid === start || mid === end) mid = (start + end) >> 1

    const node: BvhNode = { minX, minY, minZ, maxX, maxY, maxZ, left: 0, right: 0, count: 0 }
    nodes.push(node)
    node.left = build(start, mid, depth + 1)
    node.right = build(mid, end, depth + 1)
    return nodeIndex
  }

  build(0, triCount, 0)
  return { tris, order, nodes }
}

function hitsSegmentBox(
  node: BvhNode,
  ox: number, oy: number, oz: number,
  dx: number, dy: number, dz: number,
): boolean {
  let tmin = 0
  let tmax = 1

  if (dx === 0) {
    if (ox < node.minX || ox > node.maxX) return false
  } else {
    let t1 = (node.minX - ox) / dx
    let t2 = (node.maxX - ox) / dx
    if (t1 > t2) { const tmp = t1; t1 = t2; t2 = tmp }
    if (t1 > tmin) tmin = t1
    if (t2 < tmax) tmax = t2
    if (tmin > tmax) return false
  }

  if (dy === 0) {
    if (oy < node.minY || oy > node.maxY) return false
  } else {
    let t1 = (node.minY - oy) / dy
    let t2 = (node.maxY - oy) / dy
    if (t1 > t2) { const tmp = t1; t1 = t2; t2 = tmp }
    if (t1 > tmin) tmin = t1
    if (t2 < tmax) tmax = t2
    if (tmin > tmax) return false
  }

  if (dz === 0) {
    if (oz < node.minZ || oz > node.maxZ) return false
  } else {
    let t1 = (node.minZ - oz) / dz
    let t2 = (node.maxZ - oz) / dz
    if (t1 > t2) { const tmp = t1; t1 = t2; t2 = tmp }
    if (t1 > tmin) tmin = t1
    if (t2 < tmax) tmax = t2
    if (tmin > tmax) return false
  }

  return true
}

function hitsSegmentBvh(
  bvh: GeometryBvh,
  ox: number, oy: number, oz: number,
  dx: number, dy: number, dz: number,
  stack: Int32Array,
): boolean {
  const { tris, order, nodes } = bvh
  if (!hitsSegmentBox(nodes[0], ox, oy, oz, dx, dy, dz)) return false

  let top = 0
  stack[top++] = 0
  while (top > 0) {
    const node = nodes[stack[--top]]
    if (node.count > 0) {
      const end = node.left + node.count
      for (let i = node.left; i < end; i++) {
        const base = order[i] * 9
        const ax = tris[base], ay = tris[base + 1], az = tris[base + 2]
        const e1x = tris[base + 3], e1y = tris[base + 4], e1z = tris[base + 5]
        const e2x = tris[base + 6], e2y = tris[base + 7], e2z = tris[base + 8]

        const px = dy * e2z - dz * e2y
        const py = dz * e2x - dx * e2z
        const pz = dx * e2y - dy * e2x
        const det = e1x * px + e1y * py + e1z * pz
        if (Math.abs(det) < 1e-8) continue

        const invDet = 1 / det
        const tx = ox - ax, ty = oy - ay, tz = oz - az
        const u = (tx * px + ty * py + tz * pz) * invDet
        if (u < 0 || u > 1) continue

        const qx = ty * e1z - tz * e1y
        const qy = tz * e1x - tx * e1z
        const qz = tx * e1y - ty * e1x
        const v = (dx * qx + dy * qy + dz * qz) * invDet
        if (v < 0 || u + v > 1) continue

        const t = (e2x * qx + e2y * qy + e2z * qz) * invDet
        if (t > 0 && t < 1) return true
      }
    } else {
      if (hitsSegmentBox(nodes[node.left], ox, oy, oz, dx, dy, dz)) stack[top++] = node.left
      if (hitsSegmentBox(nodes[node.right], ox, oy, oz, dx, dy, dz)) stack[top++] = node.right
    }
  }
  return false
}

export type Occluder = {
  isOccluded: (origin: Vector3, target: Vector3) => boolean
}

// Builds a per-geometry BVH once so line-of-sight checks against all meshes under root stay fast during orbiting.
export function createOccluder(root: Object3D): Occluder {
  const bvhByGeometry = new Map<BufferGeometry, GeometryBvh>()
  const entries: { mesh: Mesh; bvh: GeometryBvh }[] = []

  root.traverse(object => {
    if (!(object instanceof Mesh) || !(object.geometry instanceof BufferGeometry)) return
    let bvh = bvhByGeometry.get(object.geometry)
    if (!bvh) {
      bvh = buildGeometryBvh(object.geometry)
      if (!bvh) return
      bvhByGeometry.set(object.geometry, bvh)
    }
    entries.push({ mesh: object, bvh })
  })

  const inverseWorld = new Matrix4()
  const localOrigin = new Vector3()
  const localTarget = new Vector3()
  const stack = new Int32Array(64)

  return {
    isOccluded(origin: Vector3, target: Vector3) {
      for (const { mesh, bvh } of entries) {
        if (!mesh.visible) continue
        inverseWorld.copy(mesh.matrixWorld).invert()
        localOrigin.copy(origin).applyMatrix4(inverseWorld)
        localTarget.copy(target).applyMatrix4(inverseWorld)
        const dx = localTarget.x - localOrigin.x
        const dy = localTarget.y - localOrigin.y
        const dz = localTarget.z - localOrigin.z
        if (hitsSegmentBvh(bvh, localOrigin.x, localOrigin.y, localOrigin.z, dx, dy, dz, stack)) {
          return true
        }
      }
      return false
    },
  }
}
