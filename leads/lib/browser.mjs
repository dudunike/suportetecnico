import { chromium } from 'playwright';
import { randomUUID } from 'node:crypto';

const UAS = [
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/139.0.0.0 Safari/537.36',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0.0.0 Safari/537.36',
];

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/** Pausa humana: base aleatória + "hesitação" ocasional. */
export async function humanPause(cfg, multiplicador = 1) {
  const base = cfg.delayMinMs + Math.random() * (cfg.delayMaxMs - cfg.delayMinMs);
  const hesitacao = Math.random() < 0.15 ? base * 1.6 : 0;
  await sleep(Math.round((base + hesitacao) * multiplicador));
}

/**
 * Sinal mascarado na origem: UA estável por sessão, automação desligada,
 * webdriver escondido, locale/fuso reais, perfil persistente (cookies do
 * Cloudflare sobrevivem) e uma única aba reutilizada.
 */
export async function abrirNavegador(cfg) {
  const ua = cfg.jitterUa ? UAS[Math.floor(Math.random() * UAS.length)] : UAS[0];

  const ctx = await chromium.launchPersistentContext(cfg.profileDir, {
    headless: cfg.headless,
    locale: 'pt-BR',
    timezoneId: 'America/Sao_Paulo',
    viewport: cfg.viewport,
    slowMo: cfg.slowMoMs,
    userAgent: ua,
    chromiumSandbox: true,
    args: [
      '--disable-blink-features=AutomationControlled',
      '--disable-features=IsolateOrigins,site-per-process',
      '--no-default-browser-check',
      '--no-first-run',
      `--lang=pt-BR`,
    ],
  });

  await ctx.addInitScript(() => {
    Object.defineProperty(navigator, 'webdriver', { get: () => undefined });
    Object.defineProperty(navigator, 'languages', { get: () => ['pt-BR', 'pt', 'en'] });
    Object.defineProperty(navigator, 'plugins', { get: () => [1, 2, 3] });
    window.chrome = window.chrome || { runtime: {} };
    const originalQuery = window.navigator.permissions?.query;
    if (originalQuery) {
      window.navigator.permissions.query = (p) =>
        p.name === 'notifications'
          ? Promise.resolve({ state: Notification.permission })
          : originalQuery(p);
    }
  });

  const page = ctx.pages()[0] ?? (await ctx.newPage());
  await page.setExtraHTTPHeaders({
    'accept-language': 'pt-BR,pt;q=0.9,en;q=0.8',
    'sec-ch-ua-mobile': '?0',
  });
  return { ctx, page };
}

/** Cloudflare / "verificação de tráfego" — espera o desafio passar sozinho. */
export async function passarDesafio(page, titulo = '') {
  const marcas = /Just a moment|Um momento|Verificando|account-verification|suspicious-traffic|Checking/i;
  for (let i = 0; i < 20; i++) {
    const t = `${titulo} ${await page.title().catch(() => '')}`;
    if (!marcas.test(t)) return true;
    await sleep(1500);
  }
  return false;
}

export async function rolar(page, cfg) {
  await page.mouse.wheel(0, 900 + Math.random() * 700);
  await sleep(cfg.scrollPausaMs + Math.random() * 1200);
}

export const novoId = () => randomUUID().slice(0, 8);
