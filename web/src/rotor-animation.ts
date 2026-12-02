import * as THREE from 'three'
import { STLLoader } from 'three/addons/loaders/STLLoader.js'

type RotorDefinition = {
  name: string
  pivot: [number, number, number]
  angleDeg: number
  direction: 'CW' | 'CCW'
  mirrorY?: boolean
}

type RotorManifest = { body: string; rotor: string; rotors: RotorDefinition[] }

function isManifest(value: unknown): value is RotorManifest {
  if (typeof value !== 'object' || value === null ||
      !('body' in value) || typeof value.body !== 'string' || !/^[\w.-]+\.stl$/.test(value.body) ||
      !('rotor' in value) || typeof value.rotor !== 'string' || !/^[\w.-]+\.stl$/.test(value.rotor) ||
      !('rotors' in value) || !Array.isArray(value.rotors) || value.rotors.length === 0) return false

  return value.rotors.every(rotor =>
    typeof rotor === 'object' && rotor !== null &&
    typeof rotor.name === 'string' && rotor.name.trim().length > 0 &&
    Array.isArray(rotor.pivot) && rotor.pivot.length === 3 && rotor.pivot.every(Number.isFinite) &&
    Number.isFinite(rotor.angleDeg) && (rotor.direction === 'CW' || rotor.direction === 'CCW') &&
    (rotor.mirrorY === undefined || typeof rotor.mirrorY === 'boolean'))
}

export async function loadRotorAnimation(material: THREE.Material) {
  try {
    const response = await fetch('/compiled/model.rotors.json')
    if (!response.ok) return undefined
    const manifest: unknown = await response.json()
    if (!isManifest(manifest)) return undefined

    const loader = new STLLoader()
    const [bodyGeometry, rotorGeometry] = await Promise.all([
      loader.loadAsync('/compiled/' + manifest.body),
      loader.loadAsync('/compiled/' + manifest.rotor),
    ])
    const group = new THREE.Group()
    group.add(new THREE.Mesh(bodyGeometry, material))
    const rotors = manifest.rotors.map(definition => {
      const pivot = new THREE.Group()
      pivot.position.set(...definition.pivot)
      pivot.rotation.z = THREE.MathUtils.degToRad(definition.angleDeg)
      const mesh = new THREE.Mesh(rotorGeometry, material)
      if (definition.mirrorY) mesh.scale.y = -1
      pivot.add(mesh)
      group.add(pivot)
      return { definition, pivot, rpm: 30 }
    })
    return { group, rotors }
  } catch {
    // A design can be displayed from its complete STL without animation assets.
    return undefined
  }
}

export function setupRotorAnimation(
  animation: NonNullable<Awaited<ReturnType<typeof loadRotorAnimation>>>,
  render: () => void,
) {
  const panel = document.getElementById('rotor-animation')!
  const list = document.getElementById('rotor-speeds')!
  const button = document.getElementById('rotor-play') as HTMLButtonElement
  let playing = false
  let frame: number | undefined
  let previousTime: number | undefined

  function schedule() {
    if (playing && !document.hidden && animation.rotors.some(rotor => rotor.rpm > 0) && frame === undefined) {
      frame = requestAnimationFrame(advance)
    }
  }

  function advance(time: number) {
    frame = undefined
    if (previousTime !== undefined) {
      const minutes = (time - previousTime) / 60_000
      for (const rotor of animation.rotors) {
        const direction = rotor.definition.direction === 'CCW' ? 1 : -1
        const turns = (rotor.rpm * minutes) % 1
        rotor.pivot.rotation.z = (rotor.pivot.rotation.z + direction * turns * 2 * Math.PI) % (2 * Math.PI)
      }
      render()
    }
    previousTime = time
    schedule()
  }

  function stopFrames() {
    if (frame !== undefined) cancelAnimationFrame(frame)
    frame = undefined
    previousTime = undefined
  }

  for (const [index, rotor] of animation.rotors.entries()) {
    const card = document.createElement('div')
    card.className = 'rotor-speed'
    const label = document.createElement('label')
    label.htmlFor = `rotor-speed-${index}`
    label.textContent = rotor.definition.name
    const direction = document.createElement('span')
    direction.className = 'rotor-speed-direction'
    direction.textContent = rotor.definition.direction === 'CW' ? 'Clockwise' : 'Anticlockwise'
    const inputWrapper = document.createElement('div')
    inputWrapper.className = 'rotor-speed-input'
    const input = document.createElement('input')
    input.id = label.htmlFor
    input.type = 'number'
    input.min = '0'
    input.step = 'any'
    input.value = String(rotor.rpm)
    input.setAttribute('aria-label', `${rotor.definition.name} speed in RPM`)
    const unit = document.createElement('span')
    unit.textContent = 'RPM'
    inputWrapper.append(input, unit)
    card.append(label, direction, inputWrapper)
    list.append(card)

    input.addEventListener('input', () => {
      if (!input.validity.valid || !Number.isFinite(input.valueAsNumber)) return
      rotor.rpm = input.valueAsNumber
      if (animation.rotors.every(item => item.rpm === 0)) stopFrames()
      else schedule()
    })
    input.addEventListener('blur', () => {
      if (!input.validity.valid || !Number.isFinite(input.valueAsNumber)) input.value = String(rotor.rpm)
    })
  }

  button.onclick = () => {
    playing = !playing
    button.textContent = playing ? 'Pause rotors' : 'Play rotors'
    if (playing) schedule()
    else stopFrames()
  }
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) stopFrames()
    else schedule()
  })
  panel.hidden = false
}
