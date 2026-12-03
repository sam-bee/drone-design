async page => {
  await page.emulateMedia({ colorScheme: 'light' });
  await page.evaluate(() => localStorage.removeItem('design-bench-theme'));
  // Supply a visible anchor on the default model to exercise the optional Component names overlay.
  await page.route('**/compiled/model.labels.json', route => route.fulfill({
    json: [{ name: 'Test component', detail: 'Label fixture', anchor: [0, 0, 20] }]
  }));
  // Keep /ws silent so a live playing simulator does not saturate software WebGL during screenshots.
  await page.routeWebSocket('**/ws', () => {});
  await page.reload();

  const check = (condition, message) => { if (!condition) throw new Error(message); };
  const theme = page.getByRole('button', { name: 'Dark mode' });
  const componentLabels = page.getByRole('checkbox', { name: 'Component names' });
  const weightToggle = page.getByRole('checkbox', { name: 'Weight' });
  const callout = page.getByText('Test component', { exact: true });
  const weightCallout = page.locator('#weight-label');
  const canvas = page.locator('canvas');
  const viewportImage = () => canvas.screenshot({
    style: '#component-labels, #weight-label { visibility: hidden; }'
  });

  await componentLabels.waitFor({ state: 'visible' });
  await weightToggle.waitFor({ state: 'visible' });
  await page.getByRole('button', { name: 'Default angle' }).waitFor({ state: 'visible' });
  const compBox = await componentLabels.boundingBox();
  const weightBox = await weightToggle.boundingBox();
  check(weightBox.y > compBox.y + compBox.height / 2, 'Expected Labels checkboxes in a vertical list');
  check(!(await componentLabels.isChecked()), 'Component names should start unchecked');
  check(!(await weightToggle.isChecked()), 'Weight should start unchecked');
  check(await weightCallout.isHidden(), 'Weight label should start hidden');

  await componentLabels.check();
  await callout.waitFor();
  check(await theme.getAttribute('aria-pressed') === 'false', 'Expected the light system theme');
  const lightImage = await viewportImage();

  // Toggling Weight draws the downward CG weight arrow and shows the weight in newtons.
  await weightToggle.check();
  await weightCallout.waitFor({ state: 'visible' });
  const weightText = await weightCallout.textContent();
  check(/\d+\.\d{2}\s*N/.test(weightText), `Expected weight in newtons, got "${weightText}"`);
  const withWeightImage = await viewportImage();
  check(!lightImage.equals(withWeightImage), 'Enabling Weight did not render the downward CG vector');

  await theme.click();
  check(await theme.getAttribute('aria-pressed') === 'true', 'Dark mode did not turn on');
  check(await callout.isVisible(), 'Theme switch hid the component label');
  check(await weightCallout.isVisible(), 'Theme switch hid the weight label');
  check(!withWeightImage.equals(await viewportImage()), 'Theme switch did not change the rendered viewport');

  await page.reload();
  await componentLabels.waitFor({ state: 'visible' });
  await weightToggle.waitFor({ state: 'visible' });
  check(await theme.getAttribute('aria-pressed') === 'true', 'Reload lost the dark theme');
  check(!(await componentLabels.isChecked()), 'Component names should start unchecked after reload');
  check(!(await weightToggle.isChecked()), 'Weight should start unchecked after reload');

  await componentLabels.check();
  await callout.waitFor();
  await componentLabels.uncheck();
  check(await callout.isHidden(), 'Component names did not turn off in dark mode');

  await weightToggle.check();
  await weightCallout.waitFor({ state: 'visible' });
  await weightToggle.uncheck();
  check(await weightCallout.isHidden(), 'Weight label did not turn off in dark mode');
}
