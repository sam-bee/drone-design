import * as THREE from 'three'
import { OrbitControls } from 'three/addons/controls/OrbitControls.js'
import { STLLoader } from 'three/addons/loaders/STLLoader.js'
import { setupComponentLabels } from './component-labels'
import { loadRotorAnimation, setupRotorAnimation } from './rotor-animation'
import { setupWeightOverlay } from './weight-overlay'
import './style.css'

function element<T extends HTMLElement = HTMLElement>(id: string): T {
  return document.getElementById(id) as T
}

const themeButton = element<HTMLButtonElement>('theme')
const systemTheme = matchMedia('(prefers-color-scheme: dark)')
const root = document.documentElement
let updateViewportTheme: ((dark: boolean) => void) | undefined

function isDarkTheme() {
  const theme = root.dataset.theme
  return theme ? theme === 'dark' : systemTheme.matches
}

function updateTheme() {
  const dark = isDarkTheme()
  themeButton.setAttribute('aria-pressed', String(dark))
  updateViewportTheme?.(dark)
}

themeButton.onclick = () => {
  const theme = isDarkTheme() ? 'light' : 'dark'
  root.dataset.theme = theme
  try {
    localStorage.setItem('design-bench-theme', theme)
  } catch {
    // The choice still applies to this page when storage is unavailable.
  }
  updateTheme()
}
systemTheme.addEventListener('change', () => {
  if (!root.dataset.theme) updateTheme()
})
updateTheme()

async function start() {
  const bodyMaterial = new THREE.MeshStandardMaterial({ color: '#829a90', roughness: .68, metalness: .08 })
  const componentMaterial = new THREE.MeshStandardMaterial({ color: '#2b473b', roughness: .48, metalness: .22 })
  const animation = await loadRotorAnimation(bodyMaterial, componentMaterial)
  const model = animation?.group ?? new THREE.Mesh(await new STLLoader().loadAsync('/compiled/model.stl'), bodyMaterial)

  const stage = element('stage')
  if (animation) stage.parentElement!.classList.add('has-rotors')
  const renderer = new THREE.WebGLRenderer({ antialias: true })
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2))
  stage.appendChild(renderer.domElement)
  renderer.domElement.setAttribute('aria-label', '3D model')
  const scene = new THREE.Scene()
  const background = new THREE.Color()
  scene.background = background
  const camera = new THREE.PerspectiveCamera(35, 1, .0001, 100)
  camera.up.set(0, 0, 1)
  const controls = new OrbitControls(camera, renderer.domElement)
  scene.add(model)

  const bounds = new THREE.Box3().setFromObject(model, true)
  const centre = bounds.getCenter(new THREE.Vector3())
  const radius = bounds.getBoundingSphere(new THREE.Sphere()).radius
  if (!(radius > 0)) throw new Error('The model has no measurable extent.')
  const floorZ = bounds.min.z - radius * .005

  const labelControls = element('label-controls')
  const showLabelControls = () => { labelControls.hidden = false }
  let render = () => renderer.render(scene, camera)
  const [updateComponentLabels, weightOverlay] = await Promise.all([
    setupComponentLabels(
      camera,
      model,
      element('component-labels'),
      element<HTMLInputElement>('label-components'),
      element('label-components-option'),
      showLabelControls,
    ),
    setupWeightOverlay(
      scene,
      camera,
      model,
      radius,
      stage.parentElement!,
      element('weight-label'),
      element<HTMLInputElement>('label-weight'),
      element('label-weight-option'),
      showLabelControls,
      () => render(),
    ),
  ])
  render = () => {
    weightOverlay.sync()
    renderer.render(scene, camera)
    updateComponentLabels()
    weightOverlay.update()
  }

  scene.add(new THREE.HemisphereLight(0xfff5e7, 0xadbfbd, 2))
  const key = new THREE.DirectionalLight(0xfff7e9, 2.4)
  key.position.copy(centre).addScaledVector(new THREE.Vector3(-2, -3, 5), radius)
  key.target.position.copy(centre)
  const fill = new THREE.DirectionalLight(0xe4f2ec, 0.75)
  fill.position.copy(centre).addScaledVector(new THREE.Vector3(3, 2, -1), radius)
  fill.target.position.copy(centre)
  scene.add(key, key.target, fill, fill.target)

  // Choose grid spacing in a 1, 2, 5 sequence at the scale of this design.
  const idealStep = radius / 6
  const magnitude = 10 ** Math.floor(Math.log10(idealStep))
  const stepMm = ([1, 2, 5, 10].find(value => value * magnitude >= idealStep) ?? 10) * magnitude
  const tile = document.createElement('canvas')
  tile.width = tile.height = 64
  const ink = tile.getContext('2d')!
  const texture = new THREE.CanvasTexture(tile)
  texture.colorSpace = THREE.SRGBColorSpace
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping
  texture.repeat.set(120, 120)
  texture.anisotropy = Math.min(renderer.capabilities.getMaxAnisotropy(), 8)

  function applyViewportTheme(dark: boolean) {
    const fill = getComputedStyle(stage.parentElement!).backgroundColor
    background.setStyle(fill)
    ink.fillStyle = fill
    ink.fillRect(0, 0, 64, 64)
    ink.fillStyle = dark ? '#40564b' : '#b6c5b9'
    ink.fillRect(0, 0, 2, 64)
    ink.fillRect(0, 0, 64, 2)
    texture.needsUpdate = true
    weightOverlay.setDarkTheme(dark)
  }
  applyViewportTheme(isDarkTheme())
  updateViewportTheme = dark => {
    applyViewportTheme(dark)
    render()
  }

  const grid = new THREE.Mesh(new THREE.PlaneGeometry(stepMm * 120, stepMm * 120),
    new THREE.MeshBasicMaterial({ map: texture, toneMapped: false }))
  grid.position.set(Math.round(centre.x / stepMm) * stepMm, Math.round(centre.y / stepMm) * stepMm, floorZ)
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

  if (animation) setupRotorAnimation(animation, () => render())

  element('viewport-message').hidden = true
}

start().catch(error => {
  element('viewport-message').textContent = 'Could not open design. ' + error.message
})
