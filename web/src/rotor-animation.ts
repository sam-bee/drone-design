import * as THREE from 'three'
import { STLLoader } from 'three/addons/loaders/STLLoader.js'

type RotorDefinition = {
  name: string
  pivot: [number, number, number]
  angleDeg: number
  direction: 'CW' | 'CCW'
  mirrorY?: boolean
}

type RotorManifest = { body: string; components?: string; rotor: string; rotors: RotorDefinition[] }

type SimStateMessage = {
  type: 'state'
  playing: boolean
  timeSec: number
  gpu: string
  rpms: number[]
  anglesRad: number[]
}

function isManifest(value: unknown): value is RotorManifest {
  if (typeof value !== 'object' || value === null ||
      !('body' in value) || typeof value.body !== 'string' || !/^[\w.-]+\.stl$/.test(value.body) ||
      ('components' in value && value.components !== undefined &&
        (typeof value.components !== 'string' || !/^[\w.-]+\.stl$/.test(value.components))) ||
      !('rotor' in value) || typeof value.rotor !== 'string' || !/^[\w.-]+\.stl$/.test(value.rotor) ||
      !('rotors' in value) || !Array.isArray(value.rotors) || value.rotors.length === 0) return false

  return value.rotors.every(rotor =>
    typeof rotor === 'object' && rotor !== null &&
    typeof rotor.name === 'string' && rotor.name.trim().length > 0 &&
    Array.isArray(rotor.pivot) && rotor.pivot.length === 3 && rotor.pivot.every(Number.isFinite) &&
    Number.isFinite(rotor.angleDeg) && (rotor.direction === 'CW' || rotor.direction === 'CCW') &&
    (rotor.mirrorY === undefined || typeof rotor.mirrorY === 'boolean'))
}

function isSimState(value: unknown): value is SimStateMessage {
  return typeof value === 'object' && value !== null &&
    'type' in value && value.type === 'state' &&
    'playing' in value && typeof value.playing === 'boolean' &&
    'timeSec' in value && typeof value.timeSec === 'number' &&
    'gpu' in value && typeof value.gpu === 'string' &&
    'rpms' in value && Array.isArray(value.rpms) && value.rpms.every(Number.isFinite) &&
    'anglesRad' in value && Array.isArray(value.anglesRad) && value.anglesRad.every(Number.isFinite)
}

export async function loadRotorAnimation(
  bodyMaterial: THREE.Material,
  componentMaterial: THREE.Material = bodyMaterial,
) {
  try {
    const response = await fetch('/compiled/model.rotors.json')
    if (!response.ok) return undefined
    const manifest: unknown = await response.json()
    if (!isManifest(manifest)) return undefined

    const loader = new STLLoader()
    const [bodyGeometry, componentsGeometry, rotorGeometry] = await Promise.all([
      loader.loadAsync('/compiled/' + manifest.body),
      manifest.components ? loader.loadAsync('/compiled/' + manifest.components) : Promise.resolve(undefined),
      loader.loadAsync('/compiled/' + manifest.rotor),
    ])
    const group = new THREE.Group()
    group.add(new THREE.Mesh(bodyGeometry, bodyMaterial))
    if (componentsGeometry) group.add(new THREE.Mesh(componentsGeometry, componentMaterial))
    const rotors = manifest.rotors.map(definition => {
      const pivot = new THREE.Group()
      pivot.position.set(...definition.pivot)
      pivot.rotation.z = THREE.MathUtils.degToRad(definition.angleDeg)
      const mesh = new THREE.Mesh(rotorGeometry, componentMaterial)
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
  const status = document.getElementById('sim-status')!

  let playing = false
  let socket: WebSocket | undefined
  let reconnectTimer: number | undefined
  const inputs: HTMLInputElement[] = []

  function send(payload: object) {
    if (socket?.readyState === WebSocket.OPEN) {
      socket.send(JSON.stringify(payload))
    }
  }

  function applyState(state: SimStateMessage) {
    playing = state.playing
    button.textContent = playing ? 'Pause rotors' : 'Play rotors'
    status.textContent = state.gpu ? `Connected · ${state.gpu}` : 'Connected'

    for (let i = 0; i < animation.rotors.length; i++) {
      if (i < state.anglesRad.length) {
        animation.rotors[i].pivot.rotation.z = state.anglesRad[i]
      }
      if (i < state.rpms.length) {
        animation.rotors[i].rpm = state.rpms[i]
        if (document.activeElement !== inputs[i]) {
          inputs[i].value = String(state.rpms[i])
        }
      }
    }
    render()
  }

  function connect() {
    const protocol = location.protocol === 'https:' ? 'wss:' : 'ws:'
    const ws = new WebSocket(`${protocol}//${location.host}/ws`)
    socket = ws
    status.textContent = 'Connecting to simulator…'

    ws.addEventListener('open', () => {
      button.disabled = false
      status.textContent = 'Connected'
    })

    ws.addEventListener('message', event => {
      if (typeof event.data !== 'string') return
      try {
        const parsed: unknown = JSON.parse(event.data)
        if (isSimState(parsed)) applyState(parsed)
      } catch {
        // Ignore malformed messages.
      }
    })

    ws.addEventListener('close', () => {
      if (socket !== ws) return
      socket = undefined
      button.disabled = true
      status.textContent = 'Simulator offline'
      reconnectTimer = window.setTimeout(connect, 1000)
    })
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
    inputs.push(input)

    input.addEventListener('input', () => {
      if (!input.validity.valid || !Number.isFinite(input.valueAsNumber)) return
      rotor.rpm = input.valueAsNumber
      send({ type: 'set_rpm', index, rpm: rotor.rpm })
    })
    input.addEventListener('blur', () => {
      if (!input.validity.valid || !Number.isFinite(input.valueAsNumber)) input.value = String(rotor.rpm)
    })
  }

  button.onclick = () => {
    send({ type: playing ? 'pause' : 'play' })
  }

  window.addEventListener('beforeunload', () => {
    if (reconnectTimer !== undefined) clearTimeout(reconnectTimer)
    socket?.close()
  })

  panel.hidden = false
  connect()
}
