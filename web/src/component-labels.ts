import { Object3D, PerspectiveCamera, Vector3 } from 'three'
import { createOccluder } from './occlusion'

type ComponentLabel = { name: string; detail: string; anchor: [number, number, number] }

function isLabel(value: unknown): value is ComponentLabel {
  return typeof value === 'object' && value !== null &&
    'name' in value && typeof value.name === 'string' && value.name.trim().length > 0 &&
    'detail' in value && typeof value.detail === 'string' &&
    'anchor' in value && Array.isArray(value.anchor) && value.anchor.length === 3 &&
    value.anchor.every(Number.isFinite)
}

async function loadLabels(): Promise<ComponentLabel[]> {
  try {
    const response = await fetch('/compiled/model.labels.json')
    if (!response.ok) return []
    const data: unknown = await response.json()
    return Array.isArray(data) ? data.filter(isLabel) : []
  } catch {
    // Designs can ship just the STL.
    return []
  }
}

const svgNamespace = 'http://www.w3.org/2000/svg'

function createCallout(label: ComponentLabel, layer: HTMLElement, lines: SVGSVGElement) {
  const card = document.createElement('div')
  card.className = 'component-callout'
  const title = document.createElement('strong')
  title.textContent = label.name
  card.append(title, document.createTextNode(label.detail))
  layer.append(card)

  const line = document.createElementNS(svgNamespace, 'polyline')
  const dot = document.createElementNS(svgNamespace, 'circle')
  dot.setAttribute('r', '3.5')
  const leader = document.createElementNS(svgNamespace, 'g')
  leader.append(line, dot)
  lines.append(leader)
  return { anchor: new Vector3(...label.anchor), point: new Vector3(), card, leader, line, dot }
}

export async function setupComponentLabels(
  camera: PerspectiveCamera,
  model: Object3D,
  radius: number,
  layer: HTMLElement,
  checkbox: HTMLInputElement,
  option: HTMLElement,
  onAvailable: () => void,
) {
  const lines = document.createElementNS(svgNamespace, 'svg')
  lines.setAttribute('aria-hidden', 'true')
  layer.append(lines)
  const occluder = createOccluder(model)
  const probeTarget = new Vector3()
  const surfaceBias = radius * 0.015
  let callouts: ReturnType<typeof createCallout>[] = []

  function isLineOfSightClear(anchor: Vector3) {
    probeTarget.subVectors(anchor, camera.position)
    const distance = probeTarget.length()
    const bias = Math.min(surfaceBias, distance * 0.1)
    if (distance <= bias) return true
    probeTarget.multiplyScalar((distance - bias) / distance).add(camera.position)
    return !occluder.isOccluded(camera.position, probeTarget)
  }

  function update() {
    if (layer.hidden) return
    const width = layer.clientWidth
    const height = layer.clientHeight
    const compact = width < 640

    const visible = callouts.filter(({ anchor, point, card, leader }) => {
      point.copy(anchor).project(camera)
      const inView = Math.abs(point.x) <= 1 && Math.abs(point.y) <= 1 && Math.abs(point.z) <= 1 &&
        isLineOfSightClear(anchor)
      card.hidden = !inView
      leader.style.display = inView ? '' : 'none'
      point.x = (1 + point.x) * width / 2
      point.y = (1 - point.y) * height / 2
      return inView
    })

    // Use the outside edges for text. On narrow screens those are the top and bottom.
    const across = compact ? 'y' : 'x'
    const along = compact ? 'x' : 'y'
    visible.sort((a, b) => a.point[across] - b.point[across])
    let groups: (typeof visible)[]
    if (visible.length === 1 && visible[0].point[across] > (compact ? height : width) / 2) {
      groups = [[], visible]
    } else {
      const split = Math.ceil(visible.length / 2)
      groups = [visible.slice(0, split), visible.slice(split)]
    }
    const maxGroup = Math.max(1, groups[0].length, groups[1].length)
    const inset = compact ? 8 : Math.max(16, (width - 1100) / 2)
    const cardWidth = compact ? Math.min(170, (width - 16) / maxGroup - 8) : 174

    groups.forEach((group, side) => {
      group.sort((a, b) => a.point[along] - b.point[along])
      group.forEach(({ point, card, dot, line }, index) => {
        const slot = (index + 0.5) / group.length
        card.style.width = cardWidth + 'px'
        const cardHeight = card.offsetHeight
        let x, y, endX, endY
        if (compact) {
          x = inset + (width - 2 * inset) * slot - cardWidth / 2
          y = side === 0 ? inset : height - 35 - cardHeight
          endX = x + cardWidth / 2
          endY = side === 0 ? y + cardHeight : y
        } else {
          x = side === 0 ? inset : width - inset - cardWidth
          y = (height - cardHeight) / 2 + (slot - 0.5) * Math.min(500, height * 0.8)
          endX = side === 0 ? x + cardWidth : x
          endY = y + cardHeight / 2
        }
        card.style.transform = `translate(${x}px, ${y}px)`

        const stub = side === 0 ? 12 : -12
        const bendX = endX + (compact ? 0 : stub)
        const bendY = endY + (compact ? stub : 0)
        line.setAttribute('points', `${point.x},${point.y} ${bendX},${bendY} ${endX},${endY}`)
        dot.setAttribute('cx', String(point.x))
        dot.setAttribute('cy', String(point.y))
      })
    })
  }

  const labels = await loadLabels()
  callouts = labels.map(label => createCallout(label, layer, lines))
  if (callouts.length > 0) {
    option.hidden = false
    onAvailable()
  }
  checkbox.addEventListener('change', () => {
    layer.hidden = !checkbox.checked
    update()
  })
  return update
}
