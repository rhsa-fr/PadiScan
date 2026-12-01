/**
 * Pemeriksaan visual + alur PadiScan Web lewat Chrome DevTools Protocol.
 *
 * Pemakaian:
 *   node tool/capture_ui.js <url> <outDir> [width] [height]
 *
 * Hanya alat pengembangan. Membuka Chrome headless, mengaktifkan pohon
 * semantics Flutter agar tombol bisa diklik berdasarkan teks, mengunggah foto
 * contoh, lalu menyimpan tangkapan layar tiap layar.
 */

const { spawn } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');

const url = process.argv[2] || 'http://localhost:8092/';
const outDir = process.argv[3] || path.join(process.cwd(), '.impeccable', 'review');
const width = Number(process.argv[4] || 520);
const height = Number(process.argv[5] || 1000);
const chromePath = 'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';
const debugPort = 9335;

fs.mkdirSync(outDir, { recursive: true });

const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'padiscan-cdp-'));
const chrome = spawn(chromePath, [
  '--headless=new',
  `--remote-debugging-port=${debugPort}`,
  `--user-data-dir=${profile}`,
  `--window-size=${width},${height}`,
  '--hide-scrollbars',
  '--use-gl=swiftshader',
  '--no-first-run',
  '--no-default-browser-check',
  'about:blank',
], { stdio: 'ignore' });

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function getTarget() {
  for (let attempt = 0; attempt < 40; attempt++) {
    try {
      const list = await (await fetch(`http://127.0.0.1:${debugPort}/json/list`)).json();
      const page = list.find((item) => item.type === 'page' && item.webSocketDebuggerUrl);
      if (page) return page;
    } catch {
      // Chrome belum siap.
    }
    await sleep(250);
  }
  throw new Error('Chrome DevTools tidak merespons');
}

async function main() {
  const target = await getTarget();
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    ws.onopen = resolve;
    ws.onerror = reject;
  });

  let nextId = 0;
  const pending = new Map();
  const events = [];
  ws.onmessage = (event) => {
    const message = JSON.parse(event.data);
    if (message.method) events.push(message);
    if (message.id && pending.has(message.id)) {
      const { resolve, reject } = pending.get(message.id);
      pending.delete(message.id);
      if (message.error) reject(new Error(JSON.stringify(message.error)));
      else resolve(message.result);
    }
  };

  const send = (method, params = {}) =>
    new Promise((resolve, reject) => {
      const id = ++nextId;
      pending.set(id, { resolve, reject });
      ws.send(JSON.stringify({ id, method, params }));
    });

  const shot = async (name) => {
    const { data } = await send('Page.captureScreenshot', {
      format: 'png',
      captureBeyondViewport: false,
    });
    const file = path.join(outDir, name);
    fs.writeFileSync(file, Buffer.from(data, 'base64'));
    console.log('saved', name);
  };

  const evaluate = async (expression) =>
    (await send('Runtime.evaluate', {
      expression,
      returnByValue: true,
      awaitPromise: true,
    })).result?.value;

  const click = async (x, y) => {
    await send('Input.dispatchMouseEvent', {
      type: 'mousePressed', x, y, button: 'left', clickCount: 1,
    });
    await send('Input.dispatchMouseEvent', {
      type: 'mouseReleased', x, y, button: 'left', clickCount: 1,
    });
    await sleep(600);
  };

  const wheel = async (deltaY) => {
    await send('Input.dispatchMouseEvent', {
      type: 'mouseWheel',
      x: width / 2,
      y: height / 2,
      deltaX: 0,
      deltaY,
    });
    await sleep(550);
  };

  const waitForApp = async (timeoutMs = 25000) => {
    const started = Date.now();
    while (Date.now() - started < timeoutMs) {
      const ready = await evaluate(
        `!!document.querySelector('flt-glass-pane') || !!document.querySelector('flt-semantics-placeholder')`,
      );
      if (ready) return true;
      await sleep(400);
    }
    return false;
  };

  const semantics = async () => {
    await evaluate(`document.querySelector('flt-semantics-placeholder')?.click(); true`);
    await sleep(700);
    return evaluate(`Array.from(document.querySelectorAll('flt-semantics')).map((e) => ({
      text: (e.textContent || '').trim(),
      role: e.getAttribute('role'),
      rect: (() => { const r = e.getBoundingClientRect();
        return [Math.round(r.x), Math.round(r.y), Math.round(r.width), Math.round(r.height)]; })(),
    })).filter((n) => n.text && n.rect[2] > 0 && n.rect[3] > 0)`);
  };

  const findByText = async (needle) => {
    const nodes = await semantics();
    const matches = nodes
      .filter((n) => n.text.includes(needle))
      .sort((a, b) => a.rect[2] * a.rect[3] - b.rect[2] * b.rect[3]);
    return matches[0];
  };

  const clickText = async (needle, maxScrolls = 10) => {
    for (let attempt = 0; attempt <= maxScrolls; attempt++) {
      const node = await findByText(needle);
      if (node) {
        const [, y, w, h] = node.rect;
        if (y >= 0 && y + h <= height) {
          // Biarkan canvas Flutter yang menerima pointer, bukan lapisan
          // semantics. Ini juga membuat klik dihitung sebagai user gesture
          // sehingga dialog file diizinkan browser.
          await evaluate(
            `document.querySelectorAll('flt-semantics').forEach((e) => { e.style.pointerEvents = 'none'; }); true`,
          );
          await click(node.rect[0] + w / 2, y + h / 2);
          console.log('clicked', needle);
          return true;
        }
      }
      await wheel(420);
    }
    console.log('not clickable:', needle);
    return false;
  };

  await send('Page.enable');
  await send('Runtime.enable');
  await send('DOM.enable');
  await send('Page.setInterceptFileChooserDialog', { enabled: true });
  await send('Emulation.setDeviceMetricsOverride', {
    width, height, deviceScaleFactor: 2, mobile: false,
  });

  await send('Page.navigate', { url });
  await waitForApp();
  await sleep(2500);
  await shot('phone-scanner.png');

  await semantics();
  await clickText('Pilih foto dari galeri');

  const sample = path.resolve(
    __dirname,
    '..',
    '..',
    'test_external_images',
    process.env.SAMPLE || 'external_brown_spot.jpg',
  );
  let uploaded = false;
  for (let i = 0; i < 20 && !uploaded; i++) {
    await sleep(300);

    const chooser = events.find((event) => event.method === 'Page.fileChooserOpened');
    if (chooser && fs.existsSync(sample)) {
      await send('DOM.setFileInputFiles', {
        backendNodeId: chooser.params.backendNodeId,
        files: [sample],
      });
      uploaded = true;
      console.log('uploaded via chooser');
      break;
    }

    // image_picker_web menambahkan <input file> ke host Flutter, yang bisa
    // berada di dalam shadow root. getFlattenedDocument menembus shadow DOM.
    const { nodes } = await send('DOM.getFlattenedDocument', {
      depth: -1,
      pierce: true,
    });
    const input = nodes.find((node) => {
      if (node.nodeName !== 'INPUT') return false;
      const attrs = node.attributes || [];
      for (let a = 0; a < attrs.length; a += 2) {
        if (attrs[a] === 'type' && attrs[a + 1] === 'file') return true;
      }
      return false;
    });
    if (input && fs.existsSync(sample)) {
      await send('DOM.setFileInputFiles', { nodeId: input.nodeId, files: [sample] });
      uploaded = true;
      console.log('uploaded via input');
    }
  }

  if (!uploaded) console.log('file chooser tidak muncul');

  await sleep(8000);
  await shot('phone-diagnosis.png');
  await wheel(900);
  await shot('phone-diagnosis-bottom.png');
  const opened =
    (await clickText('Susun rencana penanganan')) ||
    (await clickText('Lihat panduan perawatan'));
  if (!opened) console.log('CTA rekomendasi tidak ditemukan');
  await sleep(1200);
  await shot('phone-recommendation.png');
  await wheel(900);
  await shot('phone-recommendation-bottom.png');

  await send('Page.navigate', { url });
  await waitForApp();
  await sleep(2500);
  await clickText('Riwayat');
  await sleep(1200);
  await shot('phone-history.png');

  await clickText('Edukasi');
  await sleep(1200);
  await shot('phone-education.png');

  ws.close();
  chrome.kill();
}

main()
  .catch((error) => {
    console.error(error);
    chrome.kill();
    process.exitCode = 1;
  })
  .finally(() => {
    setTimeout(() => chrome.kill(), 400);
  });
