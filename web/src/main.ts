import * as THREE from 'three'
import { OrbitControls } from 'three/addons/controls/OrbitControls.js'
import { STLLoader } from 'three/addons/loaders/STLLoader.js'
import './style.css'

type Triple = [number, number, number]
interface Part {
  id: string
  name: string
  mesh: string
  position_m: Triple
  rotation_deg: Triple
}
interface Model { name: string; nodes: Part[] }

function element<T extends HTMLElement = HTMLElement>(id: string): T {
  return document.getElementById(id) as T
}

async function start() {
  const response = await fetch('/compiled/model.json', { cache: 'no-store' })
  if (!response.ok) throw new Error('Compile a design with make design, then reload.')
  const model: Model = await response.json()
  if (!model.nodes?.length) throw new Error('The compiled design has no components.')
  element('model-name').textContent = model.name
  document.title = model.name + ' · Design bench'

  const stage = element('stage')
  const renderer = new THREE.WebGLRenderer({ antialias: true })
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2))
  stage.appendChild(renderer.domElement)
  renderer.domElement.setAttribute('aria-label', model.name + ' in 3D')
  const scene = new THREE.Scene()
  scene.background = new THREE.Color(0xe5eae5)
  const camera = new THREE.PerspectiveCamera(35, 1, .0001, 100)
  camera.up.set(0, 0, 1)
  const controls = new OrbitControls(camera, renderer.domElement)
  const assembly = new THREE.Group()
  scene.add(assembly)
  const render = () => renderer.render(scene, camera)

  const loader = new STLLoader()
  const geometryCache = new Map<string, Promise<THREE.BufferGeometry>>()
  const parts = await Promise.all(model.nodes.map(async part => {
    let geometry = geometryCache.get(part.mesh)
    if (!geometry) {
      geometry = loader.loadAsync('/compiled/' + part.mesh)
      geometryCache.set(part.mesh, geometry)
    }
    const colour = '#647c80'
    const material = new THREE.MeshStandardMaterial({ color: colour, roughness: .64, metalness: .12 })
    const mesh = new THREE.Mesh(await geometry, material)
    mesh.position.fromArray(part.position_m)
    mesh.rotation.set(...part.rotation_deg.map(THREE.MathUtils.degToRad) as Triple, 'XYZ')
    assembly.add(mesh)
    return { part, colour, material }
  }))

  const bounds = new THREE.Box3().setFromObject(assembly)
  const centre = bounds.getCenter(new THREE.Vector3())
  const radius = bounds.getBoundingSphere(new THREE.Sphere()).radius
  if (!(radius > 0)) throw new Error('The model has no measurable extent.')
  const floorZ = bounds.min.z - radius * .005

  scene.add(new THREE.HemisphereLight(0xfff5e7, 0xadbfbd, 2))
  const key = new THREE.DirectionalLight(0xfff7e9, 2.4)
  key.position.copy(centre).addScaledVector(new THREE.Vector3(-2, -3, 5), radius)
  key.target.position.copy(centre)
  scene.add(key, key.target)

  // Choose grid spacing in a 1, 2, 5 sequence at the scale of this design.
  const idealStep = radius * 1000 / 6
  const magnitude = 10 ** Math.floor(Math.log10(idealStep))
  const stepMm = ([1, 2, 5, 10].find(value => value * magnitude >= idealStep) ?? 10) * magnitude
  const tile = document.createElement('canvas')
  tile.width = tile.height = 64
  const ink = tile.getContext('2d')!
  ink.fillStyle = '#e5eae5'
  ink.fillRect(0, 0, 64, 64)
  ink.fillStyle = '#b6c5b9'
  ink.fillRect(0, 0, 2, 64)
  ink.fillRect(0, 0, 64, 2)
  const texture = new THREE.CanvasTexture(tile)
  texture.colorSpace = THREE.SRGBColorSpace
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping
  texture.repeat.set(120, 120)
  texture.anisotropy = Math.min(renderer.capabilities.getMaxAnisotropy(), 8)
  const stepM = stepMm / 1000
  const grid = new THREE.Mesh(new THREE.PlaneGeometry(stepM * 120, stepM * 120),
    new THREE.MeshBasicMaterial({ map: texture, toneMapped: false }))
  grid.position.set(Math.round(centre.x / stepM) * stepM, Math.round(centre.y / stepM) * stepM, floorZ)
  scene.add(grid)
  element('grid-scale').textContent = stepMm + ' mm grid'

  function frame() {
    const halfFov = THREE.MathUtils.degToRad(camera.fov / 2)
    const halfAngle = Math.min(halfFov, Math.atan(Math.tan(halfFov) * camera.aspect))
    const distance = radius * 1.16 / Math.sin(halfAngle)
    camera.position.copy(centre).addScaledVector(new THREE.Vector3(.77, -1.72, .98).normalize(), distance)
    camera.near = radius * .008
    camera.far = distance + radius * 100
    camera.updateProjectionMatrix()
    controls.minDistance = radius * .12
    controls.maxDistance = radius * 70
    controls.target.copy(centre)
    controls.update()
    render()
  }

  function resize() {
    renderer.setSize(stage.clientWidth, stage.clientHeight, false)
    camera.aspect = stage.clientWidth / Math.max(stage.clientHeight, 1)
    camera.updateProjectionMatrix()
    render()
  }
  resize()
  frame()
  new ResizeObserver(resize).observe(stage)
  controls.addEventListener('change', render)
  const frameButton = element<HTMLButtonElement>('frame')
  frameButton.disabled = false
  frameButton.onclick = frame
  const gridButton = element<HTMLButtonElement>('grid')
  gridButton.disabled = false
  gridButton.onclick = () => {
    grid.visible = !grid.visible
    gridButton.setAttribute('aria-pressed', String(grid.visible))
    element('grid-scale').hidden = !grid.visible
    render()
  }

  element('count').textContent = String(parts.length)
  const buttons = parts.map(({ part, colour }) => {
    const button = document.createElement('button')
    button.type = 'button'
    button.className = 'part'
    const swatch = document.createElement('i')
    swatch.style.backgroundColor = colour
    const label = document.createElement('span')
    label.textContent = part.name || part.id
    button.title = part.id
    button.append(swatch, label)
    element('parts').appendChild(button)
    return button
  })
  function select(index: number) {
    const { part } = parts[index]
    parts.forEach(({ material }, i) => {
      buttons[i].setAttribute('aria-pressed', String(i === index))
      material.emissive.setHex(i === index ? 0x0e1610 : 0)
    })
    const axes = ['x', 'y', 'z']
    axes.forEach((axis, i) => {
      element(axis).textContent = String(Number((part.position_m[i] * 1000).toFixed(3)))
    })
    element('properties').hidden = false
    render()
  }
  buttons.forEach((button, i) => button.onclick = () => select(i))
  select(0)
  element('viewport-message').hidden = true
}

start().catch(error => {
  element('viewport-message').textContent = 'Could not open design. ' + error.message
})
