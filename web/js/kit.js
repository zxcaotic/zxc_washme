// Shared by the page: key hints, one line messages, and the sounds. Nothing here runs on its own; every change comes from a message.
const Kit = (() => {
  const el = id => document.getElementById(id);
  const handlers = {};
  let toastTimer;

  handlers.hints = m => {
    const box = el('hints');
    box.replaceChildren(...m.rows.map(r => {
      const row = document.createElement('div'), key = document.createElement('kbd'), text = document.createElement('span');
      if (r.warn) row.className = 'warn';
      key.textContent = r.key || ''; text.textContent = r.text;
      row.append(key, text);
      return row;
    }));
    box.classList.toggle('on', m.rows.length > 0);
  };
  handlers.toast = m => {
    const box = el('toast');
    box.textContent = m.text; box.dataset.kind = m.kind || ''; box.classList.add('on');
    clearTimeout(toastTimer); toastTimer = setTimeout(() => box.classList.remove('on'), m.time || 4000);
  };
  handlers.show = m => document.body.classList.toggle('quiet', !m.on);

  // sounds: decoded on first use, the audio engine sleeps while nothing plays
  const buffers = {}, loops = new Map();
  let ctx, out, sleep, busy = 0;
  function wake() {
    clearTimeout(sleep);
    if (!ctx) { ctx = new AudioContext(); out = ctx.createDynamicsCompressor(); out.threshold.value = -12; out.ratio.value = 4; out.connect(ctx.destination); }
    if (ctx.state === 'suspended') ctx.resume();
  }
  function rest() { clearTimeout(sleep); sleep = setTimeout(() => { if (ctx && !loops.size && !busy) ctx.suspend(); }, 2500); }
  const load = name => buffers[name] ||= fetch(`sounds/${name}.ogg`).then(r => r.arrayBuffer()).then(b => ctx.decodeAudioData(b)).catch(() => null);

  handlers.hit = async m => {
    wake();
    const buffer = await load(m.name); if (!buffer) return rest();
    const g = ctx.createGain(), src = ctx.createBufferSource();
    g.gain.value = m.v; g.connect(out); src.buffer = buffer; src.playbackRate.value = m.rate * (0.97 + Math.random() * 0.06); src.connect(g); src.start();
    busy++; src.onended = () => { g.disconnect(); busy--; rest(); };
  };
  handlers.loop = async m => {
    let l = loops.get(m.name);
    if (!l) { if (m.v <= 0) return; loops.set(m.name, l = {}); }
    l.v = m.v; l.rate = m.rate;
    wake();
    const buffer = await load(m.name);
    if (loops.get(m.name) !== l) return;
    if (l.v <= 0 || !buffer) {
      loops.delete(m.name);
      if (l.src) { l.g.gain.setTargetAtTime(0, ctx.currentTime, 0.08); l.src.stop(ctx.currentTime + 0.5); const g = l.g; l.src.onended = () => g.disconnect(); }
      return rest();
    }
    if (!l.src) {
      l.g = ctx.createGain(); l.g.gain.value = 0; l.g.connect(out); l.src = ctx.createBufferSource();
      l.src.buffer = buffer; l.src.loop = true; l.src.playbackRate.value = l.rate; l.src.connect(l.g); l.src.start(0, Math.random() * buffer.duration);
    }
    l.g.gain.setTargetAtTime(l.v, ctx.currentTime, 0.07); l.src.playbackRate.setTargetAtTime(l.rate, ctx.currentTime, 0.1);
  };

  window.addEventListener('message', e => { const h = e.data && handlers[e.data.a]; if (h) h(e.data); });
  return { on: (name, fn) => { handlers[name] = fn; }, el, post: (name, body) => fetch(`https://${typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'test'}/${name}`, { method: 'POST', body: JSON.stringify(body || {}) }).catch(() => {}) };
})();
