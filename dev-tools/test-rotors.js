async page => {
  const check = (condition, message) => { if (!condition) throw new Error(message); };
  const response = await page.request.get(new URL('/compiled/model.rotors.json', page.url()).href);
  check(response.ok(), 'The generated rotor manifest is missing');
  const manifest = await response.json();
  check(manifest.rotors.length === 6, 'Expected six generated rotors');
  check(manifest.rotors.map(rotor => rotor.direction).join(',') === 'CCW,CW,CCW,CW,CCW,CW',
    'The hexacopter rotor directions do not match the chosen layout');

  const degToRad = deg => deg * Math.PI / 180;
  const initialAngles = manifest.rotors.map(rotor => degToRad(rotor.angleDeg));
  const commands = [];
  let wsRoute;
  const waiters = [];
  const state = {
    type: 'state',
    playing: false,
    timeSec: 0,
    gpu: 'Test GPU',
    rpms: manifest.rotors.map(() => 0),
    commandedRpms: manifest.rotors.map(() => 30),
    anglesRad: [...initialAngles],
    pose: { positionMm: [0, 0, 0], quaternion: { w: 1, x: 0, y: 0, z: 0 } },
    forces: { thrustN: 0, groundReactionN: 0, inContact: false },
  };

  const pushState = () => wsRoute.send(JSON.stringify(state));
  const notifyWaiters = () => {
    for (let i = waiters.length - 1; i >= 0; i--) {
      if (waiters[i].predicate()) {
        waiters[i].resolve();
        waiters.splice(i, 1);
      }
    }
  };
  const waitForState = (predicate, message) => {
    if (predicate()) return Promise.resolve();
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error(message)), 3000);
      waiters.push({
        predicate,
        resolve: () => {
          clearTimeout(timer);
          resolve();
        },
      });
    });
  };

  await page.routeWebSocket('**/ws', ws => {
    wsRoute = ws;
    pushState();
    ws.onMessage(raw => {
      const msg = JSON.parse(raw);
      commands.push(msg);
      if (msg.type === 'play') {
        state.playing = true;
        pushState();
      } else if (msg.type === 'pause') {
        state.playing = false;
        pushState();
      } else if (msg.type === 'set_rpm') {
        state.commandedRpms[msg.index] = msg.rpm;
        pushState();
      } else if (msg.type === 'reset') {
        state.timeSec = 0;
        state.rpms = manifest.rotors.map(() => 0);
        state.anglesRad = [...initialAngles];
        state.pose = { positionMm: [0, 0, 0], quaternion: { w: 1, x: 0, y: 0, z: 0 } };
        state.forces = { thrustN: 0, groundReactionN: 0, inContact: false };
        pushState();
      }
      notifyWaiters();
    });
  });

  await page.reload();
  const panel = page.locator('#rotor-animation');
  await panel.waitFor({ state: 'visible' });
  const canvas = page.locator('#stage canvas');
  const play = page.getByRole('button', { name: 'Play rotors' });
  const pause = page.getByRole('button', { name: 'Pause rotors' });
  const reset = page.getByRole('button', { name: 'Reset' });
  const status = page.locator('#sim-status');
  const image = () => canvas.screenshot();

  await page.waitForFunction(() => !document.querySelector('#rotor-play').disabled);
  check((await status.textContent()).includes('Test GPU'), 'Expected simulator GPU status in header');

  for (const rotor of manifest.rotors) {
    await page.getByRole('spinbutton', { name: `${rotor.name} speed in RPM`, exact: true }).fill('0');
  }
  await page.getByRole('spinbutton', { name: `${manifest.rotors[1].name} speed in RPM`, exact: true }).fill('7.5');
  await page.getByRole('spinbutton', { name: `${manifest.rotors[4].name} speed in RPM`, exact: true }).fill('20');
  await waitForState(() => state.commandedRpms[1] === 7.5 && state.commandedRpms[4] === 20, 'RPM edits were not forwarded over WebSocket');

  const initial = await image();
  await play.click();
  await pause.waitFor({ state: 'visible' });
  check(commands.some(cmd => cmd.type === 'play'), 'Clicking Play did not send play command');

  // Deliver a simulator snapshot matching 0.5 s at 7.5 RPM CW (-22.5°) and 20 RPM CCW (+60°).
  state.timeSec = 0.5;
  state.rpms = [...state.commandedRpms];
  state.anglesRad[1] = degToRad(manifest.rotors[1].angleDeg - 22.5);
  state.anglesRad[4] = degToRad(manifest.rotors[4].angleDeg + 60);
  pushState();
  await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
  const animated = await image();
  check(!initial.equals(animated), 'WebSocket rotor angles did not change the viewport');

  await pause.click();
  await play.waitFor({ state: 'visible' });
  check(commands.some(cmd => cmd.type === 'pause'), 'Clicking Pause did not send pause command');
  check(animated.equals(await image()), 'The viewport changed while paused');

  // Verify 6-DOF rigid-body pose updates move the model and Reset restores both resting pose
  // and initial rotor angles (matching CudaPhysicsEngine::reset()).
  state.pose = {
    positionMm: [0, 0, 45],
    quaternion: { w: Math.cos(0.15), x: Math.sin(0.15), y: 0, z: 0 },
  };
  state.forces = { thrustN: 4.5, groundReactionN: 0, inContact: false };
  pushState();
  await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
  const lifted = await image();
  check(!animated.equals(lifted), 'Rigid-body pose update did not move the 3D model');
  check((await status.textContent()).includes('4.50 N'), 'Expected thrust readout in simulator status');

  await reset.click();
  await waitForState(() => commands.some(cmd => cmd.type === 'reset'), 'Clicking Reset did not send reset command');
  await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
  check(initial.equals(await image()), 'Reset did not restore resting pose and initial rotor angles');
  check((await status.textContent()).includes('0.00 N'), 'Expected Reset to zero the thrust readout');

  // Reload with the expected positions baked into the manifest and verify the rendered pixels match.
  // Keep /ws silent during this reload so a live simulator cannot overwrite the manifest angles.
  const expected = structuredClone(manifest);
  expected.rotors[1].angleDeg -= 22.5;
  expected.rotors[4].angleDeg += 60;
  await page.unrouteAll();
  await page.routeWebSocket('**/ws', () => {});
  await page.route('**/compiled/model.rotors.json', route => route.fulfill({ json: expected }));
  await page.reload();
  await panel.waitFor({ state: 'visible' });
  const expectedImage = await image();
  const differentPixels = await page.evaluate(async images => {
    const read = async source => {
      const bitmap = await createImageBitmap(await (await fetch(`data:image/png;base64,${source}`)).blob());
      const canvas = document.createElement('canvas');
      canvas.width = bitmap.width;
      canvas.height = bitmap.height;
      const context = canvas.getContext('2d');
      context.drawImage(bitmap, 0, 0);
      return context.getImageData(0, 0, bitmap.width, bitmap.height).data;
    };
    const [actual, expected] = await Promise.all(images.map(read));
    let count = 0;
    for (let i = 0; i < actual.length; i += 4) {
      if (Math.max(...[0, 1, 2].map(channel => Math.abs(actual[i + channel] - expected[i + channel]))) > 10) count++;
    }
    return count;
  }, [animated.toString('base64'), expectedImage.toString('base64')]);
  check(differentPixels < 100, `Rendered rotor positions did not match WebSocket angles (${differentPixels} pixels differ)`);

  // Legacy rotor manifests missing aerodynamic coefficients are rejected cleanly (static fallback).
  const legacy = structuredClone(manifest);
  for (const rotor of legacy.rotors) {
    delete rotor.thrustCoeffNPerRadS2;
    delete rotor.torqueCoeffNmPerRadS2;
  }
  await page.unroute('**/compiled/model.rotors.json');
  await page.route('**/compiled/model.rotors.json', route => route.fulfill({ json: legacy }));
  await page.reload();
  await page.getByRole('button', { name: 'Default angle' }).waitFor({ state: 'visible' });
  await page.waitForFunction(() => !document.querySelector('#frame').disabled);
  check(await panel.isHidden(), 'Animation controls appeared for a legacy rotor manifest without thrust/torque coefficients');

  // A design with only a complete STL remains viewable without animation controls.
  await page.unroute('**/compiled/model.rotors.json');
  await page.route('**/compiled/model.rotors.json', route => route.fulfill({ status: 404 }));
  await page.reload();
  await page.getByRole('button', { name: 'Default angle' }).waitFor({ state: 'visible' });
  await page.waitForFunction(() => !document.querySelector('#frame').disabled);
  check(await panel.isHidden(), 'The animation controls appeared for a static-only design');
  check(await canvas.isVisible(), 'The static-only design did not render');
}
