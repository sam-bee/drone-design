import * as THREE from 'three'
import { OrbitControls } from 'three/addons/controls/OrbitControls.js'
import { STLLoader } from 'three/addons/loaders/STLLoader.js'
import { setupComponentLabels } from './component-labels'
import './style.css'

function element<T extends HTMLElement = HTMLElement>(id: string): T {
  return document.getElementById(id) as T
}

async function start() {
  const geometry = await new STLLoader().loadAsync('/compiled/model.stl')

  const stage = element('stage')
  const renderer = new THREE.WebGLRenderer({ antialias: true })
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2))
  stage.appendChild(renderer.domElement)
  renderer.domElement.setAttribute('aria-label', '3D model')
  const scene = new THREE.Scene()
  scene.background = new THREE.Color(0xe5eae5)
  const camera = new THREE.PerspectiveCamera(35, 1, .0001, 100)
  camera.up.set(0, 0, 1)
  const controls = new OrbitControls(camera, renderer.domElement)
  const updateLabels = setupComponentLabels(camera, element('component-labels'), element<HTMLButtonElement>('labels'))
  const render = () => {
    renderer.render(scene, camera)
    updateLabels()
  }
  const material = new THREE.MeshStandardMaterial({ color: '#647c80', roughness: .64, metalness: .12 })
  const mesh = new THREE.Mesh(geometry, material)
  scene.add(mesh)

  const bounds = new THREE.Box3().setFromObject(mesh)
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
  const idealStep = radius / 6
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

  element('viewport-message').hidden = true
}

start().catch(error => {
  element('viewport-message').textContent = 'Could not open design. ' + error.message
})
