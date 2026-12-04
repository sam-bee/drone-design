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
    const expectedRotors = JSON.parse(fs.readFileSync('compiled/model.rotors.json', 'utf8'))
    const expectedThrustN = rpms => expectedRotors.rotors.reduce((sum, rotor, i) => {
      const omega = rpms[i] * (twoPi / 60)
      return sum + rotor.thrustCoeffNPerRadS2 * omega * omega
    }, 0)
    const initialAnglesRad = expectedRotors.rotors.map(rotor => {
      const r = (rotor.angleDeg * Math.PI / 180) % twoPi
      return r < 0 ? r + twoPi : r
    })

    check(initial.mass && Math.abs(initial.mass.weightN - expectedMass.weightN) < 1e-3,
      `Simulator weightN (${initial.mass?.weightN}) does not match compiled/model.mass.json (${expectedMass.weightN})`)
    check(initial.mass.centerOfGravityMm.every((v, i) => Math.abs(v - expectedMass.centerOfGravityMm[i]) < 1e-2),
      'Simulator centerOfGravityMm does not match compiled/model.mass.json')
    check(Array.isArray(initial.mass.inertiaTensorKgM2) && initial.mass.inertiaTensorKgM2.length === 3,
      'Missing inertiaTensorKgM2 in simulator state')
    for (let r = 0; r < 3; r++) {
      for (let c = 0; c < 3; c++) {
        check(Math.abs(initial.mass.inertiaTensorKgM2[r][c] - expectedMass.inertiaTensorKgM2[r][c]) < 1e-6,
          `Simulator inertiaTensorKgM2[${r}][${c}] does not match compiled/model.mass.json`)
      }
    }
    check(initial.pose && Array.isArray(initial.pose.positionMm) && initial.pose.quaternion,
      'Missing 6-DOF pose in simulator state')
    check(Array.isArray(initial.commandedRpms) && initial.commandedRpms.length === 6,
      'Missing commandedRpms in simulator state')
    console.log(`Connected to simulator WebSocket on ${initial.gpu} (${initial.mass.weightN.toFixed(2)} N)`)

    // Ensure paused and reset before setting test RPMs.
    ws.send(JSON.stringify({ type: 'pause' }))
    ws.send(JSON.stringify({ type: 'reset' }))
    ws.send(JSON.stringify({ type: 'set_rpms', rpms: [0, 30, 0, 0, 60, 0] }))
    const baseline = await waitFor(msg =>
      !msg.playing && msg.timeSec < 1e-6 &&
      msg.commandedRpms[1] === 30 && msg.commandedRpms[4] === 60)
    check(baseline.rpms.every(rpm => rpm === 0),
      `Expected applied rpms to be 0 before first step after reset, got [${baseline.rpms}]`)
    check(baseline.forces.thrustN === 0, `Expected 0 N thrust at reset, got ${baseline.forces.thrustN}`)

    ws.send(JSON.stringify({ type: 'play' }))
    const afterPlay = await waitFor(msg => msg.playing && msg.timeSec - baseline.timeSec >= 0.25)

    ws.send(JSON.stringify({ type: 'pause' }))
    const paused = await waitFor(msg => !msg.playing)

    const dt = paused.timeSec - baseline.timeSec
    check(dt >= 0.25, `Expected at least 0.25 s simulated time, got ${dt}`)
    check(paused.forces && paused.forces.inContact, 'Expected aircraft to remain resting on ground at low RPM')
    check(Math.abs(paused.forces.groundReactionN - expectedMass.weightN) < 0.2,
      `Resting ground reaction ${paused.forces.groundReactionN} N did not balance weight ${expectedMass.weightN} N`)
    check(Math.abs(paused.pose.positionMm[2]) < 2.0,
      `Resting altitude drifted unexpectedly: ${paused.pose.positionMm[2]} mm`)
    check(Math.abs(paused.forces.thrustN - expectedThrustN(paused.rpms)) < 1e-4,
      `Applied RPMs [${paused.rpms}] did not match frame thrust ${paused.forces.thrustN} N`)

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

    // Confirm no in-flight step publishes after playing becomes false.
    await new Promise(resolve => setTimeout(resolve, 150))
    const latest = queue.length > 0 ? queue[queue.length - 1] : paused
    check(Math.abs(latest.timeSec - paused.timeSec) < 1e-9,
      `Simulation time advanced while paused (${paused.timeSec} -> ${latest.timeSec})`)
    check(latest.anglesRad.every((angle, i) => Math.abs(angle - paused.anglesRad[i]) < 1e-6),
      'Rotors moved while paused')
    check(latest.pose.positionMm.every((v, i) => Math.abs(v - paused.pose.positionMm[i]) < 1e-6),
      'Pose moved while paused')

    // Compute hover RPM from exported mass and rotor coefficients, spin at 1.15x hover, and verify liftoff.
    const sumKt = expectedRotors.rotors.reduce((acc, rotor) => acc + rotor.thrustCoeffNPerRadS2, 0)
    const climbRpm = Math.round(Math.sqrt(expectedMass.weightN / sumKt) * (60 / twoPi) * 1.15)
    ws.send(JSON.stringify({ type: 'reset' }))
    ws.send(JSON.stringify({ type: 'set_rpms', rpms: Array(6).fill(climbRpm) }))
    await waitFor(msg => !msg.playing && msg.timeSec < 1e-6 && msg.commandedRpms.every(rpm => rpm === climbRpm))
    ws.send(JSON.stringify({ type: 'play' }))
    const airborne = await waitFor(msg => msg.playing && msg.timeSec >= 0.15)
    ws.send(JSON.stringify({ type: 'pause' }))
    const pausedAirborne = await waitFor(msg => !msg.playing)

    check(airborne.forces.thrustN > expectedMass.weightN,
      `Expected thrust (${airborne.forces.thrustN} N) > weight (${expectedMass.weightN} N)`)
    check(Math.abs(airborne.forces.thrustN - expectedThrustN(airborne.rpms)) < 1e-3,
      `Airborne applied RPMs [${airborne.rpms}] did not match thrust ${airborne.forces.thrustN} N`)
    check(!airborne.forces.inContact, `Expected aircraft to lift off ground at ${climbRpm} RPM`)
    check(airborne.pose.positionMm[2] > 5.0,
      `Expected positive climb altitude, got ${airborne.pose.positionMm[2]} mm`)

    // While paused after high-RPM flight, changing commanded RPMs to 0 must update commandedRpms
    // without overwriting the completed step's applied rpms or creating contradictory thrust.
    ws.send(JSON.stringify({ type: 'set_rpms', rpms: [0, 0, 0, 0, 0, 0] }))
    const zeroCmd = await waitFor(msg => !msg.playing && msg.commandedRpms.every(rpm => rpm === 0))
    check(Math.abs(zeroCmd.timeSec - pausedAirborne.timeSec) < 1e-9,
      'Changing commanded RPMs while paused altered simulation time')
    check(zeroCmd.rpms.every(rpm => rpm === climbRpm),
      `Changing commanded RPMs while paused overwrote completed-step rpms: [${zeroCmd.rpms}]`)
    check(Math.abs(zeroCmd.forces.thrustN - expectedThrustN(zeroCmd.rpms)) < 1e-3,
      `Frame paired inconsistent rpms [${zeroCmd.rpms}] with thrust ${zeroCmd.forces.thrustN} N`)

    // Verify reset restores clean resting pose, initial rotor angles, zero applied thrust/RPMs,
    // and clean default commanded RPMs.
    ws.send(JSON.stringify({ type: 'reset' }))
    ws.send(JSON.stringify({ type: 'set_rpms', rpms: [30, 30, 30, 30, 30, 30] }))
    const restored = await waitFor(msg =>
      !msg.playing && msg.timeSec < 1e-6 &&
      msg.commandedRpms.every(rpm => rpm === 30) &&
      Math.abs(msg.pose.positionMm[2]) < 1e-3)
    check(Math.abs(restored.pose.quaternion.w - 1.0) < 1e-6, 'Reset did not restore identity orientation')
    check(restored.rpms.every(rpm => rpm === 0) && restored.forces.thrustN === 0,
      'Reset did not clear applied RPMs and thrust')
    for (let i = 0; i < initialAnglesRad.length; i++) {
      check(Math.abs(signedDeltaRad(restored.anglesRad[i], initialAnglesRad[i])) < 1e-4,
        `Reset did not restore initial angle for rotor ${i}`)
    }

    console.log(
      `Live CUDA 6-DOF WebSocket test passed (dt=${dt.toFixed(3)}s, climb=${airborne.pose.positionMm[2].toFixed(1)}mm @ ${climbRpm} RPM, gpu=${afterPlay.gpu}).`
    )
  } finally {
    ws.close()
  }
}

main().catch(err => {
  console.error(err.message)
  process.exit(1)
})
