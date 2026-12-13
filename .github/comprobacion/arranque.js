// Comprueba que Pokehispania arranca en un navegador: carga la página,
// espera a que Godot quite la pantalla de carga y que no haya errores.
// Uso: node arranque.js <url> <captura.png> [canal]
// Con canal (p. ej. «pruebas») se pone localStorage pkh_canal antes de cargar,
// para arrancar el paquete de los probadores.
const { chromium } = require('playwright');

const url = process.argv[2];
const captura = process.argv[3] || 'captura.png';
const canal = process.argv[4] || '';
const LIMITE_MS = 120000;

(async () => {
  const navegador = await chromium.launch({
    args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
  });
  const pagina = await navegador.newPage({ viewport: { width: 960, height: 540 } });
  if (canal) {
    await pagina.addInitScript((c) => { try { localStorage.setItem('pkh_canal', c); } catch (e) {} }, canal);
  }
  const errores = [];
  const registro = [];
  pagina.on('pageerror', (e) => errores.push('Error de página: ' + e.message));
  pagina.on('console', (m) => {
    const t = m.text();
    if (/GL Driver Message/.test(t)) return;
    registro.push(m.type() + ': ' + t);
    if (m.type() === 'error') errores.push('Consola: ' + t);
  });
  pagina.on('requestfailed', (r) => {
    if (!/supabase\.co/.test(r.url())) errores.push('No carga: ' + r.url());
  });

  let arrancado = false;
  try {
    await pagina.goto(url, { waitUntil: 'load', timeout: LIMITE_MS });
    // index.html quita #status cuando el motor ya está en marcha.
    await pagina.waitForFunction(() => !document.getElementById('status'), null, { timeout: LIMITE_MS });
    await pagina.waitForTimeout(5000); // deja pintar el título
    arrancado = true;
  } catch (e) {
    errores.push('No arrancó en ' + LIMITE_MS / 1000 + ' s: ' + e.message.split('\n')[0]);
  }
  await pagina.screenshot({ path: captura });
  await navegador.close();

  console.log('--- Consola del juego' + (canal ? ' (canal ' + canal + ')' : '') + ' ---\n' + registro.join('\n'));
  if (!registro.some((l) => /Godot Engine v/.test(l))) errores.push('El motor Godot no llegó a iniciarse.');
  if (!arrancado || errores.length) {
    console.error('\nFALLO:\n- ' + errores.join('\n- '));
    process.exit(1);
  }
  console.log('\nOK: el juego arranca sin errores.');
})();
