import { abrirNavegador } from './lib/browser.mjs';
import fs from 'node:fs';

const cfg = JSON.parse(fs.readFileSync('config.json', 'utf8'));
const { ctx, page } = await abrirNavegador(cfg);

console.log('\n1) Faça login no X nesta janela (se for usar a fonte "x").');
console.log('2) Se o Reclame Aqui pedir desafio, resolva uma vez — o perfil guarda.');
console.log('3) Volte aqui e aperte Enter.\n');

await page.goto('https://x.com/login');
process.stdin.setEncoding('utf8');
process.stdin.once('data', async () => {
  await ctx.close();
  console.log('sessão salva em .profile/');
  process.exit(0);
});
