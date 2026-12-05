import fs from 'node:fs';
import path from 'node:path';
import { abrirNavegador, sleep } from './lib/browser.mjs';

const cfg = JSON.parse(fs.readFileSync('config.json', 'utf8'));
const storeDir = 'store';
const seenFile = path.join(storeDir, 'seen.json');
fs.mkdirSync(storeDir, { recursive: true });
const seen = fs.existsSync(seenFile) ? JSON.parse(fs.readFileSync(seenFile, 'utf8')) : {};

const t0 = Date.now();
const log = (m) => console.log(`[${((Date.now() - t0) / 1000).toFixed(0)}s] ${m}`);

const normalizar = (s) => (s || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
const contar = (texto, lista) => lista.reduce((n, p) => (normalizar(texto).includes(normalizar(p)) ? n + 1 : n), 0);

function horasDesde(data) {
  if (!data) return null;
  const iso = /^\d{4}-\d{2}-\d{2}$/.test(data) ? `${data}T12:00:00-03:00` : data;
  const ms = Date.parse(iso);
  return Number.isFinite(ms) ? (Date.now() - ms) / 36e5 : null;
}

function pontuar(item) {
  const texto = `${item.titulo} ${item.texto || ''}`;
  const motivos = [];
  let s = 0;

  const urg = contar(texto, cfg.palavrasUrgencia);
  if (urg) { s += Math.min(40, urg * 8); motivos.push(`${urg} sinal(is) de urgência`); }

  if (contar(texto, cfg.palavrasProduto)) { s += 10; motivos.push('cita produto'); }
  if (/não respondida|nao respondida/i.test(item.status)) { s += 15; motivos.push('sem resposta'); }

  const h = horasDesde(item.data);
  if (h !== null) {
    if (h <= 2) { s += 25; motivos.push('postado há <2h'); }
    else if (h <= 6) { s += 18; motivos.push('postado há <6h'); }
    else if (h <= 24) { s += 10; motivos.push('postado há <24h'); }
    else if (h <= 72) { s += 4; }
  }

  if (/R\$\s?[\d.,]+/i.test(texto)) { s += 5; motivos.push('tem valor em R$'); }
  if (contar(texto, cfg.baixarScore.slice(0, 3)) >= 2) { s -= 20; motivos.push('talvez já resolvido'); }

  return { score: Math.max(0, Math.min(100, s)), motivos: motivos.join(', ') };
}

function assunto(item) {
  const t = (item.titulo || '').replace(/https?:\/\/\S+/g, '').replace(/\s+/g, ' ').trim();
  return t.length > 70 ? `${t.slice(0, 67)}...` : t.toLowerCase();
}

function primeiroNome(item) {
  const nome = (item.nome || '').trim();
  if (!nome || /^consumidor/i.test(nome)) return '';
  return nome.split(/\s+/)[0];
}

function mensagem(item) {
  const tpl = cfg.mensagem[item.fonte === 'x' ? 'mention' : 'complaint'] || cfg.mensagem.complaint;
  const nome = primeiroNome(item);
  return tpl
    .replace('{saudacao}', nome ? `Oi, ${nome}! ` : 'Oi! ')
    .replace('{assunto}', assunto(item));
}

const fontes = [];
if (cfg.fontes.reclameaqui?.ativo) fontes.push(['reclameaqui', (await import('./sources/reclameaqui.mjs')).coletar]);
if (cfg.fontes.x?.ativo) fontes.push(['x', (await import('./sources/x.mjs')).coletar]);
if (cfg.fontes.mercadolivre?.ativo) fontes.push(['mercadolivre', (await import('./sources/mercadolivre.mjs')).coletar]);

const { ctx, page } = await abrirNavegador(cfg);
const brutos = [];
try {
  for (const [nome, coletar] of fontes) {
    log(`fonte ${nome}…`);
    try {
      brutos.push(...(await coletar(page, cfg, log)));
    } catch (e) {
      log(`fonte ${nome} falhou: ${e.message.split('\n')[0]}`);
    }
    await sleep(cfg.pausaEntreFontesMs);
  }
} finally {
  await ctx.close();
}

const agora = new Date().toISOString();
const isoQuando = (d) => (!d ? '' : /^\d{4}-\d{2}-\d{2}$/.test(d) ? `${d}T12:00:00-03:00` : d);
const leads = [];
for (const item of brutos) {
  const { score, motivos } = pontuar(item);
  const h = horasDesde(item.data);
  const novo = !seen[item.url];
  if (!novo && h !== null && h > 2) continue;
  if (h !== null && h > cfg.janelaHoras) continue;

  seen[item.url] = seen[item.url] || agora;
  leads.push({
    id: Buffer.from(item.url).toString('base64url').slice(-10),
    fonte: item.fonte,
    autor: item.autor || item.nome || '',
    cidade: item.cidade || '',
    uf: item.uf || '',
    titulo: item.titulo,
    trecho: (item.texto || item.trecho || '').replace(/\s+/g, ' ').slice(0, 280),
    quando: isoQuando(item.data || item.quando),
    idade: item.idade,
    status: item.status,
    url: item.url,
    score,
    motivos,
    novo,
    mensagem: mensagem(item),
  });
}

leads.sort((a, b) => b.score - a.score);
const pacote = { geradoEm: agora, total: leads.length, leads };
fs.writeFileSync('leads.json', JSON.stringify(pacote, null, 2));
// leads.js permite abrir o painel direto do disco (file:// bloqueia fetch de .json)
fs.writeFileSync('leads.js', `window.DADOS = ${JSON.stringify(pacote)};`, 'utf8');

const col = ['score', 'fonte', 'autor', 'cidade', 'uf', 'quando', 'status', 'titulo', 'trecho', 'url', 'motivos', 'mensagem'];
const csv = [col.join(';'), ...leads.map((l) => col.map((c) => `"${String(l[c] ?? '').replace(/"/g, '""')}"`).join(';'))].join('\r\n');
fs.writeFileSync('leads.csv', `\uFEFF${csv}`, 'utf8');

fs.writeFileSync(seenFile, JSON.stringify(seen, null, 2));
log(`${leads.length} leads gravados (${brutos.length} coletados). Abra painel.html`);
