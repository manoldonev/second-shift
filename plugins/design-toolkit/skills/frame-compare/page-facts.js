() => {
  // The file is one function expression, with no semicolon after it, so that a browser tool can call it as it is.
  const CONTROL = 'a[href], button, input:not([type="hidden"]), select, textarea, summary, [role="button"], [contenteditable=""], [contenteditable="true"]';
  const FOCUS_RULE = ['outline-style', 'outline-width', 'outline-color', 'box-shadow', 'border-color', 'background-color'];
  const COLOR = /(^|-)color$|^fill$|^stroke$/;
  const LENGTH = /^(space-[xy]|(row-|column-)?gap|(padding|margin|inset)(-[a-z-]+)?|(min-|max-)?(width|height)|top|right|bottom|left|text-indent|font-size|line-height|letter-spacing|word-spacing|outline-(width|offset)|border(-[a-z-]+)?-(width|radius)|stroke-width)$/;
  const NORMAL_IS_ZERO = /^(letter-spacing|(row-|column-)?gap)$/;
  const WINDOW_BOUND = /^(space-[xy]|(row-|column-)?gap|(margin|inset)(-[a-z-]+)?|(min-|max-)?(width|height)|top|right|bottom|left)$/;

  let table = null;
  let last = null;
  let run = 0;
  let reading = 0;
  let hovers = new Map();
  let defaults = new WeakMap();
  const armed = new WeakSet();

  const need = (ok, text) => { if (!ok) throw new Error(`frame-compare: ${text}`); };
  const sleep = (win, ms) => new Promise(done => win.setTimeout(done, ms));
  // A hidden tab runs no animation frame, so the timer ends the wait there.
  const paintTick = win => Promise.race([
    new Promise(done => win.requestAnimationFrame(() => win.requestAnimationFrame(done))), sleep(win, 100)]);
  const inside = (outer, node) => {
    for (let n = node; n; n = n.parentNode || n.host) if (n === outer) return true;
    return false;
  };
  const round = n => Math.round(n * 100) / 100;
  const show = v => typeof v === 'object' ? JSON.stringify(v) : String(v);
  const label = el => {
    let s = el.tagName.toLowerCase();
    if (el.id) s += '#' + el.id;
    const t = el.getAttribute('data-testid');
    if (t) s += `[data-testid="${t}"]`;
    const c = typeof el.className === 'string' ? el.className.trim().split(/\s+/).slice(0, 2).join('.') : '';
    return c ? s + '.' + c : s;
  };

  function overflowCheck(win, roots) {
    const doc = win.document;
    const css = el => win.getComputedStyle(el);
    const shown = el => {
      const r = el.getBoundingClientRect();
      if (r.width <= 1 || r.height <= 1) return false;
      if (el.checkVisibility) return el.checkVisibility({ opacityProperty: true, visibilityProperty: true });
      const s = css(el);
      return s.display !== 'none' && s.visibility !== 'hidden' && s.opacity !== '0';
    };
    const holdsFixed = s => s.transform !== 'none' || s.perspective !== 'none' || s.filter !== 'none'
      || (s.backdropFilter || 'none') !== 'none' || /paint|layout|strict|content/.test(s.contain || '')
      || /transform|perspective|filter/.test(s.willChange || '');
    const block = el => {
      const p = css(el).position;
      if (p !== 'absolute' && p !== 'fixed') return el.parentElement;
      for (let a = el.parentElement; a; a = a.parentElement) {
        const s = css(a);
        if (holdsFixed(s) || (p === 'absolute' && s.position !== 'static')) return a;
      }
      return null;
    };
    const clipper = (el, axis) => {
      for (let a = block(el); a && a !== doc.documentElement; a = block(a)) {
        const s = css(a);
        const v = axis === 'x' ? s.overflowX : s.overflowY;
        if (v !== 'visible' && s.display !== 'inline') return { a, v, s };
      }
      return null;
    };
    const els = new Set();
    for (const r of roots) { els.add(r); r.querySelectorAll('*').forEach(e => els.add(e)); }
    const rows = [];
    const passes = [];
    for (const el of els) {
      if (!shown(el)) continue;
      const b = el.getBoundingClientRect();
      for (const axis of ['x', 'y']) {
        const c = clipper(el, axis);
        if (!c || !['hidden', 'clip'].includes(c.v)) continue;
        if (axis === 'x' && c.s.textOverflow === 'ellipsis') continue;
        const p = c.a.getBoundingClientRect();
        const lo = axis === 'x' ? p.left + c.a.clientLeft : p.top + c.a.clientTop;
        const hi = lo + (axis === 'x' ? c.a.clientWidth : c.a.clientHeight);
        const past = Math.max(lo - (axis === 'x' ? b.left : b.top), (axis === 'x' ? b.right : b.bottom) - hi);
        if (past > 0.5) passes.push({ el, axis, a: c.a, px: Math.round(past), under: 0 });
      }
      const s = css(el);
      if (!((s.display.endsWith('flex') && s.flexDirection.startsWith('row')) || s.display.endsWith('grid'))) continue;
      const kids = [...el.children].filter(k => shown(k) && !['absolute', 'fixed'].includes(css(k).position));
      for (let i = 0; i < kids.length; i++) {
        for (let j = i + 1; j < kids.length; j++) {
          const m = kids[i].getBoundingClientRect();
          const n = kids[j].getBoundingClientRect();
          const w = Math.min(m.right, n.right) - Math.max(m.left, n.left);
          const h = Math.min(m.bottom, n.bottom) - Math.max(m.top, n.top);
          if (w > 0.5 && h > 0.5) rows.push({ kind: 'overlap', element: label(kids[i]), other: label(kids[j]), px: `${Math.round(w)}x${Math.round(h)}` });
        }
      }
    }
    const clips = [];
    for (const p of passes) {
      const top = clips.find(o => o.a === p.a && o.axis === p.axis);
      if (!top) { clips.push(p); continue; }
      top.under++;
      if (p.px > top.px) { top.el = p.el; top.px = p.px; }
    }
    for (const p of clips) rows.push({ kind: 'overflow', axis: p.axis, element: label(p.el), other: label(p.a), px: p.px, under: p.under });
    return { layout: doc.documentElement.clientWidth, height: win.innerHeight, rows };
  }

  const resolve = (doc, sel) => {
    const steps = [].concat(sel);
    let root = doc;
    let el = null;
    for (const step of steps) {
      if (el) root = el.shadowRoot;
      let found = [];
      try { found = root ? root.querySelectorAll(step) : []; } catch { return { why: `selector is not valid: ${step}` }; }
      if (found.length !== 1) return { why: `selector matches ${found.length}` };
      el = found[0];
    }
    return { el };
  };

  const pathTo = el => {
    const root = el.getRootNode();
    const only = s => { const m = root.querySelectorAll(s); return m.length === 1 && m[0] === el; };
    let path = '';
    for (let a = el; a; a = a.parentElement) {
      const byId = a.id && '#' + CSS.escape(a.id) + path;
      if (byId && only(byId)) { path = byId; break; }
      const place = a.parentNode ? [...a.parentNode.children].indexOf(a) + 1 : 1;
      path = `${CSS.escape(a.localName)}:nth-child(${place})${path}`;
      if (only(path) || !a.parentElement) break;
      path = ' > ' + path;
    }
    return root.host ? [].concat(pathTo(root.host), path) : path;
  };

  // The canvas gives an sRGB color back as #rrggbb or rgba(), which is exact. Any other notation, such as oklch(), has to
  // be painted, and a painted pixel is rounded. Channels are times alpha, so that all fully transparent colors are equal.
  const paint = (win, value) => {
    const canvas = win.document.createElement('canvas');
    canvas.width = canvas.height = 1;
    const c = canvas.getContext('2d', { willReadFrequently: true });
    const read = ['#000000', '#ffffff'].map(start => { c.fillStyle = start; c.fillStyle = value; return c.fillStyle; });
    if (read[0] !== read[1]) return null;
    const hex = /^#(..)(..)(..)$/.exec(read[0]);
    const rgba = /^rgba\((\d+), (\d+), (\d+), ([\d.]+)\)$/.exec(read[0]);
    let channels;
    if (hex) channels = [...hex.slice(1).map(x => parseInt(x, 16)), 255];
    else if (rgba) channels = [...rgba.slice(1, 4).map(Number), Math.round(rgba[4] * 255)];
    else {
      c.clearRect(0, 0, 1, 1);
      c.fillRect(0, 0, 1, 1);
      channels = c.getImageData(0, 0, 1, 1).data;
    }
    const [r, g, b, a] = channels;
    return { parts: [r, g, b].map(v => v * a / 255).concat(a), slack: 0, rounded: !hex && !rgba };
  };

  const parse = (win, prop, raw) => {
    const v = show(raw).trim();
    if (COLOR.test(prop)) return paint(win, v) || { why: /gradient/i.test(v) ? 'a gradient' : 'not one color' };
    if (LENGTH.test(prop)) {
      // Letter spacing tokens are as small as 0.1 px.
      const slack = /^(letter|word)-spacing$/.test(prop) ? 0.01 : 0.1;
      if (v === 'normal' && NORMAL_IS_ZERO.test(prop)) return { parts: [0], slack };
      const m = /^([+-]?\d*\.?\d+(?:e[+-]?\d+)?)(?:px)?$/i.exec(v);
      if (m) return { parts: [Number(m[1])], slack };
      return { why: v.endsWith('%') ? 'a percentage' : v === 'normal' ? `${prop} is normal` : 'not one px length' };
    }
    if (prop === 'font-weight') return /^\d+$/.test(v) ? { parts: [Number(v)], slack: 0 } : { why: 'not a number' };
    if (prop === 'font-family') {
      const first = v.split(',')[0].trim().replace(/^["']|["']$/g, '').toLowerCase();
      return first && !/[(:]/.test(v) ? { text: first } : { why: 'not a font family' };
    }
    return { why: `the script does not compare ${prop}` };
  };

  const same = (a, b) => a.text !== undefined ? a.text === b.text
    : a.parts.every((v, i) => Math.abs(v - b.parts[i]) <= a.slack + 1e-6);

  // Why two values that are not the same still do not prove a mismatch.
  const unsure = (a, b) => {
    if (a.text !== undefined) {
      const [x, y] = [a.text, b.text].map(t => t.replace(/[^\p{L}\p{N}]/gu, ''));
      // next/font renames a family to `__Inter_d65c78`, and Fontsource to `Inter Variable`.
      if (x.includes(y) || y.includes(x) || /^__.+_[0-9a-z]+$/.test(b.text)) return 'the page may use the same font under another name';
      return /^(system-ui|-apple-system|blinkmacsystemfont|ui-[a-z-]+)$/.test(b.text) ? 'the page uses a system font' : '';
    }
    return (a.rounded || b.rounded) && a.parts.every((v, i) => Math.abs(v - b.parts[i]) <= 1 + 1e-6)
      ? 'the colors are closer than the rounding of the browser' : '';
  };

  const frameSide = (win, prop, p) => {
    if (p.var === undefined) return { value: p.value, text: show(p.value) };
    const part = p.value === undefined ? '' : `, ${show(p.value)}`;
    if (!Object.hasOwn(table.vars, p.var)) return { why: `${p.var} is not in vars`, text: p.var + part };
    const own = table.vars[p.var];
    // `value` stands for one part of a composite variable. It never replaces a value that the variable itself gives.
    const whole = p.value === undefined || !parse(win, prop, own).why;
    return { value: whole ? own : p.value, text: `${p.var} = ${show(own)}${whole ? '' : part}` };
  };

  const pageSide = (c, el, prop, p) => {
    const box = el.getBoundingClientRect();
    if (prop === 'width' || prop === 'height') return { text: `${round(box[prop])}px` };
    if (prop !== 'space-x' && prop !== 'space-y') {
      const text = c.win.getComputedStyle(el).getPropertyValue(prop);
      return text ? { text } : { text: 'none', why: `the page has no value for ${prop}` };
    }
    const to = resolve(c.doc, p.to);
    if (!to.el) return { text: 'none', why: to.why };
    const other = to.el.getBoundingClientRect();
    const [lo, hi] = prop === 'space-x' ? ['left', 'right'] : ['top', 'bottom'];
    return { text: `${round(Math.max(other[lo] - box[hi], box[lo] - other[hi]))}px` };
  };

  const compare = (c, node, el) => {
    const out = { values: [], rows: [], matches: 0 };
    for (const [prop, p] of Object.entries(node.props)) {
      const page = pageSide(c, el, prop, p);
      const frame = frameSide(c.win, prop, p);
      out.values.push(`${prop}=${page.text}`);
      const row = result => out.rows.push(`${node.id}${node.state ? ` [${node.state}]` : ''} ${prop}: ${result} | frame ${frame.text} | page ${page.text}`);
      const bound = WINDOW_BOUND.test(prop);
      const f = frame.why ? frame : parse(c.win, prop, frame.value);
      const g = page.why ? page : parse(c.win, prop, page.text);
      if (bound && !c.reached) row(`not compared: layout ${c.layout} px, width ${c.width} px`);
      else if (bound && c.frameWidth === undefined) row(`not compared: no frame at ${c.width}`);
      else if (f.why || g.why) row(`not compared: ${f.why || g.why}`);
      else if (same(f, g)) out.matches++;
      else if (unsure(f, g)) row(`not compared: ${unsure(f, g)}`);
      else if (p.var === undefined) row('differs');
      else row(c.frameWidth === undefined ? 'judgment' : 'difference');
    }
    return out;
  };

  const mappedOf = c => table.nodes.map(node => ({ node, el: resolve(c.doc, node.sel).el })).filter(m => m.el);

  const nearest = (mapped, el) => {
    let best = null;
    for (const m of mapped) if (inside(m.el, el) && (!best || (m.el !== best.el && inside(best.el, m.el)))) best = m;
    return best;
  };

  const place = (c, el) => {
    const parent = nearest(mappedOf(c).filter(m => m.el !== el), el);
    const b = el.getBoundingClientRect();
    const o = parent ? parent.el.getBoundingClientRect() : { left: -c.win.scrollX, top: -c.win.scrollY };
    return `${round(b.width)}x${round(b.height)} at ${round(b.left - o.left)},${round(b.top - o.top)} in ${parent ? parent.node.id : 'the page'}`;
  };

  const rootsOf = c => {
    const els = [...new Set(mappedOf(c).map(m => m.el))];
    return els.filter(el => !els.some(o => o !== el && inside(o, el)));
  };

  const isControl = el => el.matches(CONTROL) || (el.getAttribute('tabindex') !== null && Number(el.getAttribute('tabindex')) >= 0);

  const controlsOf = c => {
    const mapped = mappedOf(c);
    const els = rootsOf(c).flatMap(r => [r, ...r.querySelectorAll('*')]).filter(isControl);
    return [...new Set(els)].map((el, i) => {
      const owner = nearest(mapped, el);
      return { n: i + 1, el, id: owner.node.id, ids: mapped.filter(m => m.el === owner.el).map(m => m.node.id) };
    });
  };

  const nameOf = k => {
    const text = (k.el.getAttribute('aria-label') || k.el.textContent || k.el.getAttribute('placeholder') || '').trim().replace(/\s+/g, ' ');
    return `#${k.n} ${k.id} ${k.el.tagName.toLowerCase()}${text ? ` "${text.slice(0, 30)}"` : ''} ${JSON.stringify(pathTo(k.el))}`;
  };

  // The controls whose state can show on a node. A field's border is often drawn by a sibling of its input.
  const controlsNear = el => {
    for (let a = el; a; a = a.parentElement) {
      if (isControl(a)) return [a];
      const held = [...a.querySelectorAll('*')].filter(isControl);
      if (held.length) return held;
    }
    return [];
  };

  // The control whose state a node of a state frame shows.
  const controlFor = el => {
    const near = controlsNear(el);
    return near.length === 1 ? near[0] : null;
  };

  const stateNodes = (c, state) => table.nodes.filter(n => n.state === state).map(node => {
    const { el, why } = resolve(c.doc, node.sel);
    const control = el && controlFor(el);
    return { node, el, control, why: why || (control ? '' : `${state} not reached (no single control holds the node)`) };
  });

  const context = options => {
    need(table, 'call load(table) before this call');
    const win = options.win || window;
    const doc = win.document;
    const layout = doc.documentElement.clientWidth;
    return { win, doc, layout, width: options.width, frameWidth: options.frameWidth, reached: layout === Math.round(options.width) };
  };

  // A call that timed out in the browser tool still runs in the page. The next call stops it here.
  const goOn = c => need(c.run === undefined || c.run === run, 'a later call replaced this one');

  const scrollTo = async (c, el) => {
    goOn(c);
    const block = el.getBoundingClientRect().height > c.win.innerHeight ? 'start' : 'center';
    el.scrollIntoView({ block, inline: 'center', behavior: 'instant' });
    await paintTick(c.win);
    goOn(c);
  };

  const snap = el => {
    const r = el.getBoundingClientRect();
    const images = [...(el.localName === 'img' ? [el] : []), ...el.querySelectorAll('img')];
    return [r.left, r.top, r.width, r.height].map(v => Math.round(v * 10)).join() + '|' + images.map(i => Number(i.complete)).join('');
  };

  // The first pass scrolls to every element, so lazy content of all of them loads during one shared half second.
  const firstPass = async (c, els) => {
    const seen = new Map();
    for (const el of els) { await scrollTo(c, el); seen.set(el, snap(el)); }
    if (els.length) await sleep(c.win, 500);
    return seen;
  };

  const visiblePart = (win, el) => {
    const r = el.getBoundingClientRect();
    const left = Math.max(r.left, 0);
    const top = Math.max(r.top, 0);
    const right = Math.min(r.right, win.document.documentElement.clientWidth);
    const bottom = Math.min(r.bottom, win.innerHeight);
    return right < left || bottom < top ? null : { x: (left + right) / 2, y: (top + bottom) / 2 };
  };

  const inView = (win, el) => {
    if (!el.isConnected) return { why: 'below the fold — it left the page' };
    if (!el.getClientRects().length) return { why: 'below the fold — it is not rendered' };
    const at = visiblePart(win, el);
    if (!at) return { why: 'below the fold — it does not scroll into view' };
    const hit = el.getRootNode().elementFromPoint(at.x, at.y);
    return { at, cover: hit && !inside(el, hit) && !inside(hit, el) ? label(hit) : '' };
  };

  const bring = async (c, el, before) => {
    const { win } = c;
    await scrollTo(c, el);
    const end = win.performance.now() + 5000;
    for (let was = before, now = snap(el); was !== now;) {
      if (win.performance.now() >= end) return { why: 'below the fold — its content still changes after 5 seconds' };
      await sleep(win, 500);
      await scrollTo(c, el);
      was = now;
      now = snap(el);
    }
    return inView(win, el);
  };

  const underPointer = (win, el) => {
    const r = el.getBoundingClientRect();
    const fills = r.left <= 0 && r.top <= 0 && r.right >= win.document.documentElement.clientWidth && r.bottom >= win.innerHeight;
    if (!fills || isControl(el)) return el.matches(':hover');
    return [...el.querySelectorAll('*')].some(e => isControl(e) && e.matches(':hover'));
  };

  const around = el => [el, ...(el.parentElement ? [el.parentElement, ...[...el.parentElement.children].filter(k => k !== el)] : [])];

  // A framework can apply its state class after the event, so the transitions are listed only after a paint.
  // An endless animation beside the control, such as a spinner, must not hold the read back.
  const settled = async (c, el) => {
    const { win } = c;
    await paintTick(win);
    const end = win.performance.now() + 5000;
    for (;;) {
      goOn(c);
      const moving = around(el).flatMap(e => e.getAnimations().filter(a => a.playState === 'running'
        && (e === el || a.effect.getComputedTiming().endTime !== Infinity)));
      if (!moving.length) return true;
      const left = end - win.performance.now();
      if (left <= 0) return false;
      await Promise.race([Promise.allSettled(moving.map(a => a.finished)), sleep(win, left)]);
    }
  };

  const activeOf = doc => {
    let a = doc.activeElement;
    while (a && a.shadowRoot && a.shadowRoot.activeElement) a = a.shadowRoot.activeElement;
    return a;
  };
  const dropFocus = doc => { const a = activeOf(doc); if (a && a !== doc.body && a.blur) a.blur(); };

  // A focused container, such as a dialog that takes the focus itself, counts only for its own node.
  const showsFocus = (doc, el) => {
    const a = activeOf(doc);
    if (!a || a === doc.body) return false;
    return a === el || (isControl(a) && (inside(el, a) || controlsNear(el).includes(a)));
  };

  const focusWhy = (doc, el) => activeOf(doc) !== el ? (el.matches(':disabled') ? 'the control is disabled' : 'the control does not take the focus')
    : !doc.hasFocus() ? 'the document has no focus'
      : el.matches(':focus-visible') ? '' : ':focus-visible does not match';

  const look = (c, el) => {
    const read = (e, props, pseudo) => {
      const s = c.win.getComputedStyle(e, pseudo);
      return new Map((props || [...s]).map(p => [p, s.getPropertyValue(p)]));
    };
    return {
      width: c.width,
      rule: new Map(around(el).map(e => [e, read(e, FOCUS_RULE)])),
      rest: new Map([null, '::before', '::after'].map(p => [p || '', read(el, null, p)])),
      count: (el.parentElement || el).querySelectorAll('*').length,
    };
  };

  const changes = (el, was, now) => {
    const listed = [];
    for (const [e, before] of was.rule) {
      const after = now.rule.get(e);
      if (after) for (const p of FOCUS_RULE) if (before.get(p) !== after.get(p)) listed.push(`${e === el ? '' : label(e) + ' '}${p} ${before.get(p)} → ${after.get(p)}`);
    }
    const other = [];
    for (const [pseudo, before] of was.rest) for (const [p, v] of now.rest.get(pseudo)) if (before.get(p) !== v) other.push(`${pseudo}${pseudo && ' '}${p}`);
    if (was.count !== now.count) other.push(`elements in and beside it ${was.count} → ${now.count}`);
    return { listed, other };
  };

  const judgeFocus = async (c, k, was, out) => {
    const { win, doc } = c;
    const say = result => { out.push(`${nameOf(k)} focus: ${result}`); };
    const calm = await settled(c, k.el);
    const why = focusWhy(doc, k.el);
    if (why) return say(`not compared: focus not reached (${why})`);
    if (!calm) return say('not compared: focus did not settle');
    if (underPointer(win, k.el)) return say('not compared: pointer on the element');
    const { listed, other } = changes(k.el, was, look(c, k.el));
    say(listed.length ? `visible: ${listed.join('; ')}`
      : `accessibility: nothing changes at :focus-visible${other.length ? `, except ${other.slice(0, 6).join(', ')}` : ''}`);
    for (const s of stateNodes(c, 'focus')) {
      if (s.control !== k.el) continue;
      const r = compare(c, s.node, s.el);
      c.judged.add(s.node);
      c.matches += r.matches;
      out.push(`${s.node.id} [focus] #${k.n}: ${r.values.join('; ')}`, ...r.rows);
    }
  };

  const focusRows = async (c, picked) => {
    const { win, doc } = c;
    const out = [];
    dropFocus(doc);
    const seen = await firstPass(c, picked.map(k => k.el));
    for (const k of picked) {
      const say = result => out.push(`${nameOf(k)} focus: ${result}`);
      const { why, cover } = await bring(c, k.el, seen.get(k.el));
      if (why) { say(`not compared: focus not reached (${why})`); continue; }
      if (cover) { say(`not compared: focus not reached (covered by ${cover})`); continue; }
      if (!await settled(c, k.el)) { say('not compared: default did not settle'); continue; }
      const was = look(c, k.el);
      if (underPointer(win, k.el)) { say('not compared: pointer on the element'); continue; }
      defaults.set(k.el, was);
      k.el.focus({ focusVisible: true, preventScroll: true });
      await judgeFocus(c, k, was, out);
      dropFocus(doc);
      await settled(c, k.el);
    }
    return out;
  };

  const heldRows = async c => {
    const el = activeOf(c.doc);
    const k = controlsOf(c).find(o => o.el === el);
    if (!k) return [`focus: not compared: focus not reached (the focus is on ${el ? label(el) : 'nothing'}, which is no control of the table)`];
    const was = defaults.get(el);
    if (!was || was.width !== c.width) return [`${nameOf(k)} focus: not compared: focus not reached (its default rendering was not read at ${c.width} px)`];
    const { why, cover } = inView(c.win, el);
    if (why || cover) return [`${nameOf(k)} focus: not compared: focus not reached (${why || `covered by ${cover}`})`];
    const out = [];
    await judgeFocus(c, k, was, out);
    return out;
  };

  const keepHover = (c, k) => {
    const had = hovers.get(k.el);
    if (had && (had.pending || !had.why)) return;
    const { win, doc } = c;
    const h = { k, pending: true, lines: [], nodes: [] };
    hovers.set(k.el, h);
    h.done = (async () => {
      const calm = await settled({ win }, k.el);
      if (!k.el.matches(':hover')) h.why = 'hover not reached (the pointer left the control)';
      else if (activeOf(doc) === k.el) h.why = 'hover not reached (the control has the focus)';
      else if (!calm) h.why = 'hover did not settle';
      else {
        const own = table.nodes.filter(n => !n.state && resolve(doc, n.sel).el === k.el)
          .flatMap(n => Object.keys(n.props)).filter(p => !WINDOW_BOUND.test(p));
        const s = win.getComputedStyle(k.el);
        h.values = [...new Set([...own, 'color', ...FOCUS_RULE])].map(p => `${p}=${s.getPropertyValue(p)}`).join('; ');
        for (const n of stateNodes(c, 'hover')) {
          if (n.control !== k.el) continue;
          const r = compare(c, n.node, n.el);
          h.nodes.push(n.node);
          h.lines.push(`${n.node.id} [hover] #${k.n}: ${r.values.join('; ')}`, ...r.rows, `matches: ${r.matches}`);
        }
      }
    })().catch(e => { h.why = `hover not reached (${e.message})`; }).then(() => { h.pending = false; });
  };

  const arm = win => {
    if (armed.has(win.document)) return;
    armed.add(win.document);
    const entered = e => {
      if (reading || !last || last.doc !== win.document) return;
      const target = e.composedPath()[0];
      for (const k of controlsOf(last)) if (inside(k.el, target)) keepHover(last, k);
    };
    // The pointer can already be on the control when the read ends. Then only a move reports it.
    for (const type of ['pointerover', 'pointermove']) win.document.addEventListener(type, entered, true);
  };

  const overflow = c => {
    if (!c.reached) return [`overflow: not compared: overflow check (width not reached: layout ${c.layout} px)`];
    const roots = rootsOf(c);
    if (!roots.length) return ['overflow: not compared: overflow check (no node of the table is on the page)'];
    const lost = table.nodes.filter(n => !resolve(c.doc, n.sel).el).map(n => n.id);
    const { rows } = overflowCheck(c.win, roots);
    return [
      ...(rows.length ? rows.map(r => r.kind === 'overlap'
        ? `layout defect: overlap: ${r.element} and ${r.other} by ${r.px} px`
        : `layout defect: overflow ${r.axis}: ${r.element} passes ${r.other} by ${r.px} px, under ${r.under}`) : ['overflow: none']),
      ...(lost.length ? [`overflow check without: ${lost.join(', ')}`] : []),
    ];
  };

  const load = t => {
    need(t && t.vars && typeof t.vars === 'object', 'load needs `vars`, the variables of the frame by name');
    need(Array.isArray(t.nodes) && t.nodes.length, 'load needs `nodes`, a list with at least one node');
    const isSel = s => (typeof s === 'string' && s) || (Array.isArray(s) && s.length && s.every(x => typeof x === 'string' && x));
    for (const n of t.nodes) {
      need(n && typeof n.id === 'string' && n.id, 'a node has no `id`');
      need(isSel(n.sel), `node ${n.id} has no \`sel\``);
      need(n.props && typeof n.props === 'object', `node ${n.id} has no \`props\``);
      need([undefined, 'hover', 'focus'].includes(n.state), `node ${n.id} has a \`state\` that is not hover or focus`);
      for (const [prop, p] of Object.entries(n.props)) {
        need(p && (p.var !== undefined || p.value !== undefined), `${prop} of node ${n.id} has no \`var\` and no \`value\``);
        need(!prop.startsWith('space-') || isSel(p.to), `${prop} of node ${n.id} has no \`to\``);
      }
    }
    table = t;
    last = null;
    hovers = new Map();
    defaults = new WeakMap();
    return `loaded: ${t.nodes.length} nodes, ${Object.keys(t.vars).length} variables`;
  };

  const readAll = async (c, options) => {
    const { win } = c;
    const { ids, focus } = options;
    const had = activeOf(c.doc);
    dropFocus(c.doc);
    if (had && had !== c.doc.body) await settled(c, had);
    const controls = focus ? controlsOf(c) : [];
    for (const id of ids || []) {
      if (typeof id === 'number') need(focus && id >= 1 && id <= controls.length, `\`ids\` names control ${id}, which needs \`focus: true\` and a control with that number`);
      else need(table.nodes.some(n => n.id === id), `\`ids\` names node ${id}, which is not in the table`);
    }
    const out = [];
    const picked = table.nodes.filter(n => !ids || ids.includes(n.id));
    const plain = picked.filter(n => !n.state);
    const seen = await firstPass(c, [...new Set(plain.map(n => resolve(c.doc, n.sel).el).filter(Boolean))]);
    const rows = [];
    for (const node of plain) {
      const { el, why } = resolve(c.doc, node.sel);
      if (!el) { out.push(`${node.id}: not compared: ${why}`); continue; }
      const { why: hidden, cover } = await bring(c, el, seen.get(el));
      if (hidden) { out.push(`${node.id}: not compared: ${hidden}`); continue; }
      const free = !underPointer(win, el);
      const r = compare(c, node, el);
      const where = place(c, el);
      if (!free || underPointer(win, el)) { out.push(`${node.id}: not compared: pointer on the element`); continue; }
      if (showsFocus(c.doc, el)) { out.push(`${node.id}: not compared: focus on the element`); continue; }
      c.matches += r.matches;
      out.push([`${node.id}: ${where}`, ...r.values, ...(cover ? [`covered by ${cover}`] : [])].join('; '));
      rows.push(...r.rows);
    }
    out.push(...rows);
    if (focus) out.push(...await focusRows(c, controls.filter(k => !ids || ids.includes(k.n) || k.ids.some(id => ids.includes(id)))));
    for (const state of ['hover', 'focus']) {
      for (const s of stateNodes(c, state)) {
        if (!picked.includes(s.node) || c.judged.has(s.node)) continue;
        out.push(`${s.node.id} [${state}]: ${s.why ? `not compared: ${s.why}`
          : state === 'hover' ? 'waits for hovered()'
            : focus ? 'not compared: focus not reached (see its control)' : 'waits for a read with focus'}`);
      }
    }
    out.push(`matches: ${c.matches}`);
    if (ids) return [...out, 'overflow: not run, because the call has ids'];
    const used = new Set(table.nodes.flatMap(n => Object.values(n.props).map(p => p.var)));
    const unused = Object.keys(table.vars).filter(v => !used.has(v));
    return [...out, ...overflow(c), `unused variables: ${unused.join(', ') || 'none'}`];
  };

  const read = async (options = {}) => {
    const c = context(options);
    need(Number.isFinite(options.width), 'read needs `width`, the width that is rendered');
    need([undefined, false, true, 'held'].includes(options.focus), '`focus` is true or "held"');
    need(options.ids === undefined || Array.isArray(options.ids), '`ids` is a list of node ids and control numbers');
    c.run = ++run;
    c.matches = 0;
    c.judged = new Set();
    const head = `width ${c.width} px: layout ${c.layout} px, viewport height ${c.win.innerHeight} px, ${c.frameWidth === undefined ? 'no frame' : `frame ${c.frameWidth} px`}`;
    if (options.overflowOnly) return [head, ...overflow(c)].join('\n');
    if (!options.ids && options.focus !== 'held') hovers = new Map();
    last = c;
    arm(c.win);
    reading = c.run;
    try {
      const lines = options.focus === 'held' ? [...await heldRows(c), `matches: ${c.matches}`] : await readAll(c, options);
      return [head, ...lines].join('\n');
    } finally { if (reading === c.run) reading = 0; }
  };

  const aim = async (control, options = {}) => {
    const c = context(options);
    const { win, doc } = c;
    need([undefined, 'self', 'before'].includes(options.focus), '`focus` of aim is "self" or "before"');
    const all = controlsOf(c);
    const el = typeof control === 'number' ? (all[control - 1] || {}).el : control && resolve(doc, control).el;
    const k = all.find(o => o.el === el);
    need(el && k, `aim finds no control ${JSON.stringify(control)}`);
    c.run = ++run;
    dropFocus(doc);
    const seen = await firstPass(c, [el]);
    const { why } = await bring(c, el, seen.get(el));
    if (why) return `${nameOf(k)}: not reached (${why})`;
    let focus = '';
    if (options.focus === 'self') {
      el.focus({ focusVisible: true, preventScroll: true });
      const calm = await settled(c, el);
      const failed = focusWhy(doc, el) || (calm ? '' : 'focus did not settle') || (underPointer(win, el) ? 'pointer on the element' : '');
      focus = failed ? `, focus check failed: ${failed}` : ', focus check passed';
    } else if (options.focus === 'before') {
      const stops = [...el.getRootNode().querySelectorAll('*')].filter(e => e === el
        || (isControl(e) && e.tabIndex >= 0 && !e.matches(':disabled') && e.getClientRects().length));
      const before = stops[stops.indexOf(el) - 1];
      if (before) before.focus({ preventScroll: true });
      focus = before && activeOf(doc) === before ? `, focus is on ${label(before)} before it: press Tab` : ', focus check failed: no control before it takes the focus';
    }
    const { why: gone, at, cover } = inView(win, el);
    if (gone) return `${nameOf(k)}: not reached (${gone})${focus}`;
    let { x, y } = at;
    for (let w = win; w !== window && w.frameElement; w = w.parent) {
      const f = w.frameElement;
      const r = f.getBoundingClientRect();
      x += r.left + f.clientLeft;
      y += r.top + f.clientTop;
    }
    const off = x < 0 || y < 0 || x > window.innerWidth || y > window.innerHeight;
    return `${nameOf(k)}: center ${Math.round(x)},${Math.round(y)}${off ? ' (outside the window)' : ''}${cover ? `, covered by ${cover}` : ''}${focus}`;
  };

  const hovered = async (options = {}) => {
    const c = context(options);
    need(last && last.doc === c.doc, 'hovered needs a `read` of this window first');
    need(last.layout === c.layout, `the layout width changed from ${last.layout} to ${c.layout} px since the last \`read\``);
    const all = controlsOf(last);
    for (const k of all) if (k.el.matches(':hover')) keepHover(last, k);
    await Promise.all([...hovers.values()].map(h => h.done));
    const list = [...hovers.values()].sort((a, b) => a.k.n - b.k.n);
    const done = new Set(list.flatMap(h => h.nodes));
    const missed = all.filter(k => !hovers.has(k.el)).map(k => `#${k.n}`);
    return [
      `width ${last.width} px: layout ${c.layout} px`,
      ...list.flatMap(h => [`${nameOf(h.k)} hover: ${h.why ? `not compared: ${h.why}` : h.values}`, ...h.lines]),
      ...stateNodes(last, 'hover').filter(s => !done.has(s.node)).map(s => `${s.node.id} [hover]: not compared: ${s.why || 'hover not reached'}`),
      ...(missed.length ? [`the pointer entered no: ${missed.join(', ')}`] : []),
    ].join('\n');
  };

  window.__frameCompare = { load, read, aim, hovered };
  return 'page-facts: ready';
}
