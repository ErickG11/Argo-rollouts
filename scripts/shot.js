// Capturas: panel de Argo, aplicación, o salida real de un comando
const { chromium } = require('playwright');
const fs = require('fs');
const [mode, out, arg] = process.argv.slice(2);
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1400, height: 900 } });
  if (mode === 'term') {
    const text = fs.readFileSync(arg, 'utf8').replace(/&/g, '&amp;').replace(/</g, '&lt;');
    await page.setContent(`<body style="margin:0;background:#111;color:#eee"><pre style="padding:16px;font:14px monospace">${text}</pre>`);
  } else if (mode === 'panel') {
    await page.goto('http://localhost:3100/rollouts/');
    await page.getByText(arg, { exact: true }).first().click({ timeout: 15000 });
    await page.waitForTimeout(4000);
  } else {
    await page.goto(arg);
    await page.waitForTimeout(6000);
  }
  await page.screenshot({ path: out, fullPage: true });
  await browser.close();
})().catch(e => { console.error(e.message); process.exit(1); });
