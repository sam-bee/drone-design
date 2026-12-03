const fs = require('fs')
const port = process.env.DRONE_DESIGN_WEB_PORT || '8090'
const url = `ws://127.0.0.1:${port}/ws`
const twoPi = 2 * Math.PI

function check(condition, message) {
  if (!condition) throw new Error(message)
}

function signedDeltaRad(from, to) {
  let d = (to - from) % twoPi
  if (d > Math.PI) d -= twoPi
  if (d < -Math.PI) d += twoPi
  return d
}

async function main() {
  const ws = new WebSocket(url)
  const queue = []
  let waiter = null

  ws.addEventListener('message', event => {
    const msg = JSON.parse(event.data)
    if (waiter) {
      const resolve = waiter
      waiter = null
      resolve(msg)
    } else {
      queue.push(msg)
    }
  })

  await new Promise((resolve, reject) => {
    ws.addEventListener('open', resolve, { once: true })
    ws.addEventListener('error', () => reject(new Error(`Could not connect to ${url}`)), { once: true })
  })

  const nextMessage = (timeoutMs = 3000) => {
    if (queue.length > 0) return Promise.resolve(queue.shift())
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        waiter = null
        reject(new Error('Timed out waiting for simulator state'))
      }, timeoutMs)
      waiter = msg => {
        clearTimeout(timer)
        resolve(msg)
      }
    })
  }

  const waitFor = async (predicate, timeoutMs = 3000) => {
    const deadline = Date.now() + timeoutMs
    while (Date.now() < deadline) {
      const msg = await nextMessage(Math.max(100, deadline - Date.now()))
      if (predicate(msg)) return msg
    }
    throw new Error('Timed out waiting for matching simulator state')
  }

  try {
    const initial = await nextMessage()
    check(initial.type === 'state', 'Expected initial state frame')
    check(initial.anglesRad.length === 6, `Expected 6 rotors, got ${initial.anglesRad.length}`)
    check(typeof initial.gpu === 'string' && initial.gpu.length > 0, 'Missing CUDA GPU name in state')
    const expectedMass = JSON.parse(fs.readFileSync('compiled/model.mass.json', 'utf8'))
    check(initial.mass && Math.abs(initial.mass.weightN - expectedMass.weightN) < 1e-3,
      `Simulator weightN (${initial.mass?.weightN}) does not match compiled/model.mass.json (${expectedMass.weightN})`)
    check(initial.mass.centerOfGravityMm.every((v, i) => Math.abs(v - expectedMass.centerOfGravityMm[i]) < 1e-2),
      'Simulator centerOfGravityMm does not match compiled/model.mass.json')
    console.log(`Connected to simulator WebSocket on ${initial.gpu} (${initial.mass.weightN.toFixed(2)} N)`)

    // Ensure paused before setting test RPMs.
    ws.send(JSON.stringify({ type: 'pause' }))
    ws.send(JSON.stringify({ type: 'set_rpms', rpms: [0, 30, 0, 0, 60, 0] }))
    const baseline = await waitFor(msg => !msg.playing && msg.rpms[1] === 30 && msg.rpms[4] === 60)

    ws.send(JSON.stringify({ type: 'play' }))
    const afterPlay = await waitFor(msg => msg.playing && msg.timeSec - baseline.timeSec >= 0.25)

    ws.send(JSON.stringify({ type: 'pause' }))
    const paused = await waitFor(msg => !msg.playing)

    const dt = paused.timeSec - baseline.timeSec
    check(dt >= 0.25, `Expected at least 0.25 s simulated time, got ${dt}`)

    // Stopped rotors stay fixed; rotor 1 spins CW (-30 RPM); rotor 4 spins CCW (+60 RPM).
    for (const stopped of [0, 2, 3, 5]) {
      const moved = Math.abs(signedDeltaRad(baseline.anglesRad[stopped], paused.anglesRad[stopped]))
      check(moved < 1e-4, `Stopped rotor ${stopped} moved by ${moved} rad`)
    }
    const deltaCw = signedDeltaRad(baseline.anglesRad[1], paused.anglesRad[1])
    const deltaCcw = signedDeltaRad(baseline.anglesRad[4], paused.anglesRad[4])
    const expectedCw = -30 * (twoPi / 60) * dt
    const expectedCcw = 60 * (twoPi / 60) * dt
    check(Math.abs(deltaCw - expectedCw) < 0.05,
      `CW rotor 1 delta ${deltaCw} rad did not match expected ${expectedCw} rad`)
    check(Math.abs(deltaCcw - expectedCcw) < 0.05,
      `CCW rotor 4 delta ${deltaCcw} rad did not match expected ${expectedCcw} rad`)

    // Confirm no further motion while paused.
    await new Promise(resolve => setTimeout(resolve, 150))
    const latest = queue.length > 0 ? queue[queue.length - 1] : paused
    check(latest.anglesRad.every((angle, i) => Math.abs(angle - paused.anglesRad[i]) < 1e-6),
      'Rotors moved while paused')

    // Restore clean default RPMs.
    ws.send(JSON.stringify({ type: 'set_rpms', rpms: [30, 30, 30, 30, 30, 30] }))
    await waitFor(msg => msg.rpms.every(rpm => rpm === 30))

    console.log(`Live CUDA WebSocket test passed (dt=${dt.toFixed(3)}s, gpu=${afterPlay.gpu}).`)
  } finally {
    ws.close()
  }
}

main().catch(err => {
  console.error(err.message)
  process.exit(1)
})
