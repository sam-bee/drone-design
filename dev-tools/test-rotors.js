async page => {
  const check = (condition, message) => { if (!condition) throw new Error(message); };
  const response = await page.request.get(new URL('/compiled/model.rotors.json', page.url()).href);
  check(response.ok(), 'The generated rotor manifest is missing');
  const manifest = await response.json();
  check(manifest.rotors.length === 6, 'Expected six generated rotors');
  check(manifest.rotors.map(rotor => rotor.direction).join(',') === 'CCW,CW,CCW,CW,CCW,CW',
    'The hexacopter rotor directions do not match the chosen layout');

  // Advance animation frames explicitly so that the expected angle is independent of CI speed.
  await page.addInitScript(() => {
    let nextId = 1;
    const callbacks = new Map();
    window.requestAnimationFrame = callback => {
      const id = nextId++;
      callbacks.set(id, callback);
      return id;
    };
    window.cancelAnimationFrame = id => callbacks.delete(id);
    window.advanceRotorFrames = time => {
      const pending = [...callbacks.values()];
      callbacks.clear();
      pending.forEach(callback => callback(time));
      return pending.length;
    };
  });
  await page.reload();
  const panel = page.locator('#rotor-animation');
  await panel.waitFor({ state: 'visible' });
  const canvas = page.locator('#stage canvas');
  const play = page.getByRole('button', { name: 'Play rotors' });
  const pause = page.getByRole('button', { name: 'Pause rotors' });
  const image = () => canvas.screenshot();
  const advance = time => page.evaluate(value => window.advanceRotorFrames(value), time);

  for (const rotor of manifest.rotors) {
    await page.getByRole('spinbutton', { name: `${rotor.name} speed in RPM`, exact: true }).fill('0');
  }
  await page.getByRole('spinbutton', { name: `${manifest.rotors[1].name} speed in RPM`, exact: true }).fill('7.5');
  await page.getByRole('spinbutton', { name: `${manifest.rotors[4].name} speed in RPM`, exact: true }).fill('20');
  const initial = await image();
  await play.click();
  check(await advance(0) > 0 && await advance(500) > 0, 'Playing did not schedule animation frames');
  const animated = await image();
  check(!initial.equals(animated), 'Independent rotor speeds did not change the viewport');
  await pause.click();
  check(await advance(1000) === 0, 'Pausing did not cancel the animation frame');
  check(animated.equals(await image()), 'The viewport changed while paused');
  await play.click();
  check(await advance(2000) > 0 && await advance(2500) > 0, 'Resuming did not schedule animation frames');
  await pause.click();
  check(!animated.equals(await image()), 'The rotors did not move after resuming');

  // Reload with the expected positions after the first half-second. Four rotors stay at zero,
  // one turns 60° CCW and the other turns 22.5° CW. The stationary outer rotors
  // preserve the scene bounds and therefore the camera framing across reloads.
  const expected = structuredClone(manifest);
  expected.rotors[1].angleDeg -= 22.5;
  expected.rotors[4].angleDeg += 60;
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
  check(differentPixels < 100, `Rotor motion did not match the independent speeds and directions (${differentPixels} pixels differ)`);

  // A design with only a complete STL remains viewable without animation controls.
  await page.unroute('**/compiled/model.rotors.json');
  await page.route('**/compiled/model.rotors.json', route => route.fulfill({ status: 404 }));
  await page.reload();
  await page.getByRole('button', { name: 'Frame model' }).waitFor({ state: 'visible' });
  await page.waitForFunction(() => !document.querySelector('#frame').disabled);
  check(await panel.isHidden(), 'The animation controls appeared for a static-only design');
  check(await canvas.isVisible(), 'The static-only design did not render');
}
