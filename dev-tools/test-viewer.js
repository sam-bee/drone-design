async page => {
  await page.emulateMedia({ colorScheme: 'light' });
  await page.evaluate(() => localStorage.removeItem('design-bench-theme'));
  // Supply a visible anchor on the default model to exercise the optional Labels control.
  await page.route('**/compiled/model.labels.json', route => route.fulfill({
    json: [{ name: 'Test component', detail: 'Label fixture', anchor: [0, 0, 20] }]
  }));
  await page.reload();

  const check = (condition, message) => { if (!condition) throw new Error(message); };
  const theme = page.getByRole('button', { name: 'Dark mode' });
  const labels = page.getByRole('button', { name: 'Labels' });
  const callout = page.getByText('Test component', { exact: true });
  const canvas = page.locator('canvas');
  const viewportImage = () => canvas.screenshot({ style: '#component-labels { visibility: hidden; }' });

  await labels.click();
  await callout.waitFor();
  check(await theme.getAttribute('aria-pressed') === 'false', 'Expected the light system theme');
  const lightImage = await viewportImage();
  await theme.click();
  check(await theme.getAttribute('aria-pressed') === 'true', 'Dark mode did not turn on');
  check(await callout.isVisible(), 'Theme switch hid the component label');
  check(!lightImage.equals(await viewportImage()), 'Theme switch did not change the rendered viewport');

  await page.reload();
  await labels.waitFor();
  check(await theme.getAttribute('aria-pressed') === 'true', 'Reload lost the dark theme');
  check(await labels.getAttribute('aria-pressed') === 'false', 'Labels should start off');
  await labels.click();
  await callout.waitFor();
  await labels.click();
  check(await callout.isHidden(), 'Labels did not turn off in dark mode');
}
