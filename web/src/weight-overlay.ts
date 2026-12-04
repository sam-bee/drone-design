import * as THREE from 'three'

type MassProperties = {
  totalMassG: number
  weightN: number
  centerOfGravityMm: [number, number, number]
}

function isMassProperties(value: unknown): value is MassProperties {
  return typeof value === 'object' && value !== null &&
    'totalMassG' in value && typeof value.totalMassG === 'number' && Number.isFinite(value.totalMassG) && value.totalMassG > 0 &&
    'weightN' in value && typeof value.weightN === 'number' && Number.isFinite(value.weightN) && value.weightN > 0 &&
    'centerOfGravityMm' in value && Array.isArray(value.centerOfGravityMm) &&
    value.centerOfGravityMm.length === 3 && value.centerOfGravityMm.every(Number.isFinite)
}

async function loadMassProperties(): Promise<MassProperties | undefined> {
  try {
    const response = await fetch('/compiled/model.mass.json')
    if (!response.ok) return undefined
    const data: unknown = await response.json()
    return isMassProperties(data) ? data : undefined
  } catch {
    // Designs can ship without mass metadata.
    return undefined
  }
}

export async function setupWeightOverlay(
  scene: THREE.Scene,
  camera: THREE.PerspectiveCamera,
  model: THREE.Object3D,
  radius: number,
  viewport: HTMLElement,
  callout: HTMLElement,
  checkbox: HTMLInputElement,
  option: HTMLElement,
  onAvailable: () => void,
  render: () => void,
) {
  const material = new THREE.MeshBasicMaterial({
    color: '#c44327',
    depthTest: false,
    transparent: true,
    opacity: 0.94,
  })

  const group = new THREE.Group()
  group.visible = false
  group.renderOrder = 10
  scene.add(group)

  const localCg = new THREE.Vector3()
  const worldCg = new THREE.Vector3()
  const labelAnchor = new THREE.Vector3()
  const projected = new THREE.Vector3()
  let arrowLabelOffsetZ = 0
  let ready = false

  function sync() {
    if (!ready) return
    worldCg.copy(localCg).applyMatrix4(model.matrixWorld)
    group.position.copy(worldCg)
  }

  function update() {
    if (!ready || !checkbox.checked) {
      callout.hidden = true
      return
    }
    sync()
    labelAnchor.set(worldCg.x, worldCg.y, worldCg.z + arrowLabelOffsetZ)
    projected.copy(labelAnchor).project(camera)
    const inView = Math.abs(projected.x) <= 1 && Math.abs(projected.y) <= 1 && Math.abs(projected.z) <= 1
    callout.hidden = !inView
    if (!inView) return

    const width = viewport.clientWidth
    const height = viewport.clientHeight
    const rawX = (1 + projected.x) * width / 2 + 14
    const rawY = (1 - projected.y) * height / 2 - callout.offsetHeight / 2
    const x = Math.min(Math.max(rawX, 10), Math.max(10, width - callout.offsetWidth - 10))
    const y = Math.min(Math.max(rawY, 10), Math.max(10, height - callout.offsetHeight - 36))
    callout.style.transform = `translate(${x}px, ${y}px)`
  }

  function setDarkTheme(dark: boolean) {
    material.color.set(dark ? '#ff8b6a' : '#c44327')
  }

  const mass = await loadMassProperties()
  if (mass) {
    localCg.set(...mass.centerOfGravityMm)
    const arrowLength = Math.max(localCg.z + 24, radius * 0.42)
    const headLength = arrowLength * 0.24
    const shaftLength = arrowLength - headLength
    const headRadius = Math.max(3.5, radius * 0.024)
    const shaftRadius = headRadius * 0.34
    const cgRadius = headRadius * 0.9

    const cgMarker = new THREE.Mesh(new THREE.SphereGeometry(cgRadius, 20, 16), material)
    cgMarker.renderOrder = 10

    const shaft = new THREE.Mesh(new THREE.CylinderGeometry(shaftRadius, shaftRadius, shaftLength, 20), material)
    shaft.rotation.x = Math.PI / 2
    shaft.position.set(0, 0, -shaftLength / 2)
    shaft.renderOrder = 10

    // Cone apex points along +Y by default; rotating -90 deg around X points it along -Z.
    const head = new THREE.Mesh(new THREE.ConeGeometry(headRadius, headLength, 24), material)
    head.rotation.x = -Math.PI / 2
    head.position.set(0, 0, -shaftLength - headLength / 2)
    head.renderOrder = 10

    group.add(cgMarker, shaft, head)
    arrowLabelOffsetZ = -arrowLength + headLength * 0.5

    const value = document.createElement('strong')
    value.textContent = `${mass.weightN.toFixed(2)} N`
    const detail = document.createTextNode(`Weight · ${Math.round(mass.totalMassG)} g`)
    callout.replaceChildren(value, detail)

    ready = true
    sync()
    option.hidden = false
    onAvailable()
  }

  checkbox.addEventListener('change', () => {
    group.visible = ready && checkbox.checked
    render()
  })

  return { sync, update, setDarkTheme }
}
