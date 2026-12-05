import { chromium } from 'playwright';
import path from 'node:path';
const ctx = await chromium.launchPersistentContext('.profile', { headless: true, viewport: { width: 1280, height: 1000 } });
const page = await ctx.newPage();
await page.goto('file:///' + path.resolve('painel.html').replace(/\\/g, '/'));
await page.waitForTimeout(1200);
await page.screenshot({ path: 'painel-preview.png', fullPage: true });
console.log('ok', await page.title());
await ctx.close();
