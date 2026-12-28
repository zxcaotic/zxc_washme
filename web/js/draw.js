// The mouse while somebody writes. It only reports where the pointer is; the game works out where that is on the glass.
(() => {
  const pad = Kit.el('pad'), body = document.body;
  let on = false, down = false, sending = false, keys = {}, rest;
  const queue = [];

  // one message after the other, so that nothing overtakes; what the mouse does meanwhile travels together
  async function pump() {
    if (sending) return;
    sending = true;
    while (queue.length) { const m = queue.shift(); await Kit.post(m.name, m.data); }
    sending = false;
  }
  const tell = (name, data) => { queue.push({ name, data }); pump(); };
  const add = e => {
    let last = queue[queue.length - 1];
    if (!last || last.name !== 'move') queue.push(last = { name: 'move', data: { p: [] } });
    last.data.p.push(+(e.clientX / innerWidth).toFixed(5), +(e.clientY / innerHeight).toFixed(5));
  };

  function lift() {
    if (!down) return;
    down = false; body.classList.remove('down'); tell('up');
    rest = setTimeout(() => body.classList.remove('busy'), 350); // the bar stays dim between two letters
  }
  pad.addEventListener('pointerdown', e => {
    if (!on || e.button !== 0 || down) return;
    pad.setPointerCapture(e.pointerId);
    clearTimeout(rest); down = true; body.classList.add('down', 'busy');
    tell('down', { x: e.clientX / innerWidth, y: e.clientY / innerHeight });
  });
  pad.addEventListener('pointermove', e => {
    if (!down) return;
    const all = e.getCoalescedEvents ? e.getCoalescedEvents() : [];
    (all.length ? all : [e]).forEach(add);
    pump();
  });
  pad.addEventListener('pointerup', e => { if (e.button === 0) lift(); });
  pad.addEventListener('pointercancel', lift);
  window.addEventListener('blur', lift);

  const act = { undo: () => tell('undo'), view: () => tell('view'), done: () => { lift(); tell('done'); } };
  document.querySelectorAll('#bar button').forEach(b => b.addEventListener('click', () => { b.blur(); if (on) act[b.dataset.do](); }));
  window.addEventListener('contextmenu', e => { e.preventDefault(); if (on && !down) act.undo(); });
  window.addEventListener('keydown', e => {
    if (!on || e.repeat) return;
    const k = e.key.toUpperCase();
    if (e.key === 'Escape' || e.key === 'Enter') { e.preventDefault(); act.done(); }
    else if (k === keys.undo) act.undo();
    else if (k === keys.view) act.view();
  });

  Kit.on('draw', m => {
    on = m.on; lift(); body.classList.toggle('draw', on);
    if (!on) return;
    Kit.el('word').textContent = m.text.write;
    keys = { undo: String(m.keys.undo || '').toUpperCase(), view: String(m.keys.view || '').toUpperCase() };
    document.querySelectorAll('#bar button').forEach(b => {
      b.lastElementChild.textContent = m.text[b.dataset.do];
      if (keys[b.dataset.do] !== undefined) b.firstElementChild.textContent = keys[b.dataset.do];
    });
  });
})();
