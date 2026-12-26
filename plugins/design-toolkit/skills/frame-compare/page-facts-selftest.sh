#!/usr/bin/env bash
# Runs the real page-facts.js in node on a small fake window. It does not prove a real browser.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
command -v node >/dev/null 2>&1 || { echo "FAIL: node is not on PATH, so page-facts.js was not run"; exit 1; }
[ -f "$HERE/page-facts.js" ] || { echo "FAIL: $HERE/page-facts.js is missing"; exit 1; }

node - "$HERE/page-facts.js" <<'JS'
const fs = require('fs');

let failed = 0;
const check = (name, ok, detail) => {
  console.log(`${ok ? 'ok' : 'FAIL'}: ${name}`);
  if (!ok) { failed++; console.log(String(detail).replace(/^/gm, '    ')); }
};

const BASE = {
  display: 'block', position: 'static', visibility: 'visible', opacity: '1', transform: 'none', perspective: 'none', filter: 'none',
  'overflow-x': 'visible', 'overflow-y': 'visible', 'flex-direction': 'row', 'text-overflow': 'clip', color: 'rgb(0, 0, 0)',
  'background-color': 'rgba(0, 0, 0, 0)', 'border-color': 'rgb(0, 0, 0)', 'box-shadow': 'none', 'outline-style': 'none',
  'outline-width': '0px', 'outline-color': 'rgb(0, 0, 0)', 'line-height': 'normal', 'letter-spacing': 'normal',
};
const camel = p => p.replace(/-([a-z])/g, (_, c) => c.toUpperCase());

class El {
  constructor(win, tag, { id = '', box = [0, 0, 10, 10], css = {}, hover = {}, focus = {}, lateFocus = null, text = '', attrs = {} } = {}, kids = []) {
    Object.assign(this, { win, localName: tag, tagName: tag.toUpperCase(), id, box, css, hoverCss: hover, focusCss: focus, lateFocus, own: text, attrs, className: '' });
    this.lateOn = false;
    this.moving = [];
    this.children = kids;
    this.parentNode = null;
    for (const k of kids) k.parentNode = this;
  }
  get parentElement() { return this.parentNode instanceof El ? this.parentNode : null; }
  get textContent() { return this.own + this.children.map(k => k.textContent).join(''); }
  get isConnected() { return true; }
  get clientLeft() { return 0; }
  get clientTop() { return 0; }
  get clientWidth() { return this.box[2]; }
  get clientHeight() { return this.box[3]; }
  get tabIndex() { return 0; }
  getAttribute(n) { return this.attrs[n] ?? null; }
  getRootNode() { return this.win.document; }
  getClientRects() { return [1]; }
  getBoundingClientRect() {
    const [left, top, width, height] = this.box;
    return { left, top, width, height, right: left + width, bottom: top + height };
  }
  getAnimations() { return this.moving; }
  scrollIntoView() {}
  all() { return this.children.flatMap(k => [k, ...k.all()]); }
  querySelectorAll(sel) { return this.all().filter(e => e.matches(sel)); }
  matches(sel) {
    return sel.split(',').some(one => {
      const s = one.trim();
      if (s === ':hover') return this.win.pointer !== null && [this, ...this.all()].includes(this.win.pointer);
      if (s === ':focus-visible') return this.win.document.activeElement === this;
      if (s === ':disabled') return 'disabled' in this.attrs;
      if (s[0] === '#') return this.id === s.slice(1);
      return s === '*' || /^[a-z]+/.exec(s)?.[0] === this.localName;
    });
  }
  focus() {
    if ('disabled' in this.attrs) return;
    this.win.document.activeElement = this;
    if (this.lateFocus) this.win.requestAnimationFrame(() => this.startLateFocus());
  }
  // The framework sets its focus class one frame after the event, and a transition of 250 ms leads to the new value.
  startLateFocus() {
    const finished = new Promise(done => this.win.setTimeout(() => { this.moving = []; this.lateOn = true; done(); }, 250));
    this.moving = [{ playState: 'running', finished, effect: { getComputedTiming: () => ({ endTime: 250 }) } }];
  }
  blur() { this.win.document.activeElement = this.win.document.body; this.lateOn = false; }
}

// A canvas ignores a fillStyle that it cannot parse and keeps the old one:
// https://html.spec.whatwg.org/multipage/canvas.html#dom-context-2d-fillstyle
// It gives an sRGB color back as #rrggbb or rgba(), and an oklch() color as oklch():
// https://drafts.csswg.org/css-color-4/#serializing-color-values
const OKLCH = 'oklch(0.985 0.002 247.839)';
const serialize = c => (c.text ? c.text : c[3] === 255 ? '#' + c.slice(0, 3).map(x => x.toString(16).padStart(2, '0')).join('')
  : `rgba(${c.slice(0, 3).join(', ')}, ${Math.round(c[3] / 2.55) / 100})`);
const rgba = v => {
  if (v === OKLCH) return Object.assign([249, 250, 251, 255], { text: v });
  let m = /^#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})?$/i.exec(v);
  if (m) return m.slice(1, 5).map((x, i) => (x === undefined ? (i === 3 ? 255 : 0) : parseInt(x, 16)));
  m = /^rgba?\((\d+), (\d+), (\d+)(?:, ([\d.]+))?\)$/.exec(v);
  return m ? [+m[1], +m[2], +m[3], m[4] === undefined ? 255 : Math.round(m[4] * 255)] : null;
};
const canvas = () => {
  let style = [0, 0, 0, 255];
  return { getContext: () => ({
    get fillStyle() { return serialize(style); },
    set fillStyle(v) { style = rgba(v) || style; },
    clearRect() {}, fillRect() {}, getImageData: () => ({ data: style }),
  }) };
};

const makeWindow = (width, build) => {
  let now = 0;
  let open = 0;
  const later = f => { open++; setImmediate(() => { open--; f(); }); };
  const listeners = {};
  const win = {
    pointer: null, innerHeight: 800, innerWidth: width, scrollX: 0, scrollY: 0,
    performance: { now: () => now },
    setTimeout: (f, ms) => later(() => { now += ms; f(); }),
    requestAnimationFrame: later,
    idle: async () => { while (open) await new Promise(done => setImmediate(done)); },
    getComputedStyle: (el, pseudo) => {
      const s = pseudo ? {} : { ...BASE, ...el.css, ...(el.matches(':hover') ? el.hoverCss : {}), ...(win.document.activeElement === el ? el.focusCss : {}), ...(el.lateOn ? el.lateFocus : {}) };
      const out = Object.keys(s);
      for (const [k, v] of Object.entries(s)) out[camel(k)] = v;
      out.getPropertyValue = p => s[p] ?? '';
      return out;
    },
  };
  win.window = win;
  const body = new El(win, 'body', { box: [0, 0, width, 800] }, build((tag, o, kids) => new El(win, tag, o, kids)));
  const html = new El(win, 'html', { box: [0, 0, width, 800] }, [body]);
  win.document = {
    documentElement: html, body, activeElement: body, children: [html],
    hasFocus: () => true, createElement: canvas,
    querySelectorAll: sel => [html, ...html.all()].filter(e => e.matches(sel)),
    elementFromPoint: () => null,
    addEventListener: (type, f) => { (listeners[type] ||= []).push(f); },
  };
  html.parentNode = win.document;
  win.point = el => { win.pointer = el; for (const f of listeners.pointerover || []) f({ composedPath: () => [el] }); };
  const source = fs.readFileSync(process.argv[2], 'utf8');
  new Function('window', 'CSS', `return (${source}\n)`)(win, { escape: s => s })();
  return win;
};

const screen = width => makeWindow(width, el => [
  el('main', { id: 'card', box: [0, 0, 300, 200], css: { 'background-color': 'rgb(255, 255, 255)', 'padding-left': '16px', 'overflow-x': 'hidden' } }, [
    el('h1', { id: 'title', box: [16, 16, 200, 24], css: {
      color: 'rgb(26, 26, 26)', 'font-size': '18px', 'font-weight': '600', 'font-family': '"Inter", sans-serif', 'line-height': 'normal' } }),
    el('button', { id: 'save', text: 'Save', box: [16, 60, 80, 32], hover: { 'background-color': 'rgb(0, 0, 200)' }, focus: { 'outline-style': 'solid' } }),
    el('button', { id: 'skip', text: 'Skip', box: [104, 60, 80, 32] }),
    el('p', { id: 'long', box: [16, 100, 320, 20] }),
  ]),
]);

const vars = {
  ink: '#1A1A1A', 'ink/soft': '#444444', surface: '#FFFFFF', 'space/4': '16', 'space/6': '24', 'width/card': '320', leading: '150%',
  title: 'Font(family: "Inter", style: Semi Bold, size: 16, weight: 600, lineHeight: 24)', 'blue/hover': '#0000FF', unused: '4',
};
const table = {
  vars,
  nodes: [
    { id: '1:1', sel: '#card', props: { 'background-color': { var: 'surface' }, 'padding-left': { var: 'space/6' }, width: { var: 'width/card' } } },
    { id: '1:2', sel: '#title', props: {
      color: { var: 'ink' }, 'font-size': { var: 'title', value: 16 }, 'font-weight': { var: 'title', value: 600 },
      'font-family': { value: 'Inter' }, 'line-height': { var: 'leading' }, 'letter-spacing': { value: 0 },
      'space-y': { to: '#save', value: 24 }, 'box-shadow': { value: '0 1px 2px #000' } } },
    { id: '1:3', sel: '#save', props: { 'background-color': { value: '#00000000' }, 'space-x': { to: '#skip', var: 'space/4' }, color: { var: 'gone' } } },
    { id: '1:4', sel: 'button', props: {} },
    { id: '1:5', sel: '#none', props: {} },
  ],
};
const line = (text, start) => text.split('\n').find(l => l.startsWith(start)) || '';
const has = (name, text, start, rest) => check(name, line(text, start) === start + rest, text);

(async () => {
  let win = screen(375);
  win.__frameCompare.load(table);
  let out = await win.__frameCompare.read({ width: 375, frameWidth: 375, focus: true });
  check('one call gives the width, a line for each node, the overflow, the focus and the unused variables', [
    'width 375 px: layout 375 px, viewport height 800 px, frame 375 px',
    '1:1: 300x200 at 0,0 in the page; background-color=rgb(255, 255, 255); padding-left=16px; width=300px',
    '1:4: not compared: selector matches 2', '1:5: not compared: selector matches 0',
    'layout defect: overflow x: p#long passes main#card by 36 px, under 0',
    'unused variables: ink/soft, blue/hover, unused',
  ].every(l => out.split('\n').includes(l)) && line(out, '1:2: 200x24 at 16,16 in 1:1; ') && line(out, '1:3: 80x32 '), out);
  has('a bound mismatch is a difference with the variable and both values', out, '1:1 padding-left: ', 'difference | frame space/6 = 24 | page 16px');
  has('a bound size is a difference at the width of the frame', out, '1:1 width: ', 'difference | frame width/card = 320 | page 300px');
  has('a part of a composite variable is compared', out, '1:2 font-size: ', `difference | frame title = ${vars.title}, 16 | page 18px`);
  has('a bound space is measured between the two boxes', out, '1:3 space-x: ', 'difference | frame space/4 = 16 | page 8px');
  has('a mismatch with no variable is `differs`', out, '1:2 space-y: ', 'differs | frame 24 | page 20px');
  check('an equal color in another notation, an equal weight and a family list give no row',
    !['1:2 color', '1:2 font-weight', '1:2 font-family', '1:2 letter-spacing', '1:1 background-color', '1:3 background-color'].some(s => line(out, s)) && line(out, 'matches: ') === 'matches: 6', out);
  has('a percentage is not compared, with both values', out, '1:2 line-height: ', 'not compared: a percentage | frame leading = 150% | page normal');
  has('a shadow is not compared, with both values', out, '1:2 box-shadow: ', 'not compared: the script does not compare box-shadow | frame 0 1px 2px #000 | page none');
  has('a variable that is not in vars is not compared', out, '1:3 color: ', 'not compared: gone is not in vars | frame gone | page rgb(0, 0, 0)');
  check('focus: a control with an outline is visible, one with no change is an accessibility row',
    line(out, '#1 1:3 button "Save" "#save" focus: ').endsWith('visible: outline-style none → solid')
    && line(out, '#2 1:1 button "Skip" "#skip" focus: ').endsWith('accessibility: nothing changes at :focus-visible'), out);

  win.point(win.document.querySelectorAll('#save')[0]);
  await win.idle();
  win.point(win.document.querySelectorAll('#skip')[0]);
  out = await win.__frameCompare.hovered();
  check('one hovered call gives the values of every control that the pointer entered',
    /background-color=rgb\(0, 0, 200\)/.test(line(out, '#1 1:3 button "Save" "#save" hover: '))
    && /background-color=rgba\(0, 0, 0, 0\)/.test(line(out, '#2 1:1 button "Skip" "#skip" hover: ')), out);

  win = screen(375);
  win.__frameCompare.load({ vars, nodes: [{ id: '2:1', sel: '#save', state: 'hover', props: { 'background-color': { var: 'blue/hover' } } }] });
  await win.__frameCompare.read({ width: 375, frameWidth: 375 });
  win.point(win.document.querySelectorAll('#save')[0]);
  out = await win.__frameCompare.hovered();
  has('a node of a hover frame is compared while the control is hovered', out, '2:1 [hover] background-color: ', 'difference | frame blue/hover = #0000FF | page rgb(0, 0, 200)');
  win = screen(375);
  win.__frameCompare.load(table);
  await win.__frameCompare.read({ width: 375, frameWidth: 375 });
  win.point(win.document.querySelectorAll('#save')[0]);
  win.pointer = null;
  out = await win.__frameCompare.hovered();
  has('a control that the pointer left too early is not reached', out, '#1 1:3 button "Save" "#save" hover: ', 'not compared: hover not reached (the pointer left the control)');

  win = screen(375);
  win.__frameCompare.load(table);
  await win.__frameCompare.read({ width: 375, frameWidth: 375, focus: true });
  out = await win.__frameCompare.aim(2, { focus: 'before' });
  check('aim gives the center of the control, puts the focus on the one before it and gives no computed value',
    out === '#2 1:1 button "Skip" "#skip": center 144,76, focus is on button#save before it: press Tab', out);
  win.document.activeElement = win.document.querySelectorAll('#skip')[0];
  out = await win.__frameCompare.read({ width: 375, frameWidth: 375, focus: 'held' });
  check('a held read judges only the control that has the focus, and does not move it',
    line(out, '#2 1:1 button "Skip" "#skip" focus: ').endsWith('accessibility: nothing changes at :focus-visible')
    && !line(out, '#1') && win.document.activeElement.id === 'skip', out);

  win = screen(1440);
  win.__frameCompare.load(table);
  out = await win.__frameCompare.read({ width: 1440, frameWidth: 1200 });
  has('a frame of another width in the class still compares a bound size', out, '1:1 width: ', 'difference | frame width/card = 320 | page 300px');
  out = await win.__frameCompare.read({ width: 1440 });
  has('no frame of the class: a size is not compared', out, '1:1 width: ', 'not compared: no frame at 1440 | frame width/card = 320 | page 300px');
  has('no frame of the class: another bound mismatch is a judgment', out, '1:1 padding-left: ', 'judgment | frame space/6 = 24 | page 16px');
  out = await win.__frameCompare.read({ width: 1280, frameWidth: 1280 });
  has('a width that is not reached: a size is not compared', out, '1:1 width: ', 'not compared: layout 1440 px, width 1280 px | frame width/card = 320 | page 300px');
  has('a width that is not reached: padding is still compared', out, '1:1 padding-left: ', 'difference | frame space/6 = 24 | page 16px');
  has('a width that is not reached: no overflow result', out, 'overflow: ', 'not compared: overflow check (width not reached: layout 1440 px)');

  win.pointer = win.document.querySelectorAll('#title')[0];
  out = await win.__frameCompare.read({ width: 1440, frameWidth: 1440, ids: ['1:2'] });
  check('ids reads only that node, and a node under the pointer is not compared',
    line(out, '1:2: ') === '1:2: not compared: pointer on the element' && !line(out, '1:1'), out);

  win = screen(375);
  win.__frameCompare.load({ vars, nodes: [{ id: '4:1', sel: '#card', props: { 'padding-left': { var: 'space/6', value: 16 } } }] });
  const timedOut = win.__frameCompare.read({ width: 375, frameWidth: 375 }).then(() => 'finished', e => e.message);
  out = await win.__frameCompare.read({ width: 375, frameWidth: 375 });
  has('a typed value does not replace the value of a plain variable', out, '4:1 padding-left: ', 'difference | frame space/6 = 24 | page 16px');
  check('a new read stops the one that still runs', (await timedOut) === 'frame-compare: a later call replaced this one', await timedOut);

  const compareOne = async (prop, frame, page) => {
    const w = makeWindow(375, el => [el('p', { id: 'one', css: { [prop]: page } })]);
    w.__frameCompare.load({ vars: { token: frame }, nodes: [{ id: '5:1', sel: '#one', props: { [prop]: { var: 'token' } } }] });
    return line(await w.__frameCompare.read({ width: 375, frameWidth: 375 }), `5:1 ${prop}: `).replace(/^.*?: /, '');
  };
  const RENAMED = 'not compared: the page may use the same font under another name';
  for (const [name, prop, frame, page, result] of [
    ['two opaque colors one step apart are a difference', 'color', '#FAFAFA', 'rgb(249, 250, 251)', 'difference'],
    ['two colors with alpha one step apart are a difference', 'color', '#1A1A1A80', 'rgba(27, 26, 26, 0.5)', 'difference'],
    ['an equal color with alpha gives no row', 'color', '#1A1A1A80', 'rgba(26, 26, 26, 0.5)', ''],
    ['an oklch color that paints the same gives no row', 'color', '#F9FAFB', OKLCH, ''],
    ['an oklch color one step apart is not compared', 'color', '#FAFAFA', OKLCH, 'not compared: the colors are closer than the rounding of the browser'],
    ['another oklch color is a difference', 'color', '#EEEEEE', OKLCH, 'difference'],
    ['a missing letter spacing of 0.1 px is a difference', 'letter-spacing', '0.1', 'normal', 'difference'],
    ['a letter spacing that is 0.1 px off is a difference', 'letter-spacing', '0.5', '0.4px', 'difference'],
    ['a letter spacing that an em value rounds gives no row', 'letter-spacing', '0.15', '0.14994px', ''],
    ['a family that next/font renamed is not compared', 'font-family', 'Inter', '"__Inter_d65c78", "__Inter_Fallback_d65c78"', RENAMED],
    ['a variable font of Fontsource is not compared', 'font-family', 'Inter', '"Inter Variable", sans-serif', RENAMED],
    ['a local font that next/font named is not compared', 'font-family', 'SF Pro', '__brand_d65c78', RENAMED],
    ['a system font is not compared', 'font-family', 'SF Pro', '-apple-system, sans-serif', 'not compared: the page uses a system font'],
    ['another family is a difference', 'font-family', 'Inter', 'Arial, sans-serif', 'difference'],
  ]) {
    out = await compareOne(prop, frame, page);
    check(name, out === (result && `${result} | frame token = ${frame} | page ${page}`), out);
  }

  const late = () => {
    const w = makeWindow(375, el => [el('button', { id: 'late', text: 'Late', lateFocus: { 'box-shadow': 'blue 0px 0px 0px 2px' } })]);
    w.__frameCompare.load({ vars, nodes: [{ id: '6:1', sel: '#late', props: {} }] });
    return w;
  };
  out = await late().__frameCompare.read({ width: 375, frameWidth: 375, focus: true });
  check('focus: a style that the framework applies after the event, with a transition, is visible',
    out.includes('"#late" focus: visible: box-shadow none → blue 0px 0px 0px 2px'), out);
  win = late();
  out = await win.__frameCompare.aim(1, { focus: 'self' });
  check('aim returns when that style is final, so a focus crop shows it',
    out.endsWith('focus check passed') && win.document.querySelectorAll('#late')[0].lateOn, out);

  const field = () => {
    const w = makeWindow(375, el => [
      el('div', { id: 'field' }, [
        el('input', { id: 'name', css: { 'border-color': 'rgb(68, 68, 68)' }, focus: { 'border-color': 'rgb(0, 0, 255)' } }),
        el('button', { id: 'clear' }), el('span', { id: 'edge' })]),
      el('div', {}, [el('p', { id: 'hint' }), el('button', { id: 'send' })]),
    ]);
    const border = { 'border-color': { var: 'ink/soft' } };
    w.__frameCompare.load({ vars, nodes: ['name', 'field', 'edge', 'hint'].map(id => ({ id, sel: `#${id}`, props: border })) });
    w.document.activeElement = w.document.querySelectorAll('#name')[0];
    return w;
  };
  win = field();
  out = await win.__frameCompare.read({ width: 375, frameWidth: 375 });
  check('a field that has the focus before the read is compared in its default rendering',
    line(out, 'name: ').endsWith('border-color=rgb(68, 68, 68)') && !line(out, 'name border-color'), out);
  win = field();
  win.document.activeElement.blur = () => {};
  out = await win.__frameCompare.read({ width: 375, frameWidth: 375 });
  check('a page that keeps the focus: the field, its wrapper and its sibling are not compared, and another node is',
    ['name', 'field', 'edge'].every(id => line(out, `${id}: `) === `${id}: not compared: focus on the element` && !line(out, `${id} border-color`))
    && line(out, 'hint border-color: ') === `hint border-color: difference | frame ink/soft = ${vars['ink/soft']} | page rgb(0, 0, 0)`, out);

  const error = f => { try { f(); return ''; } catch (e) { return e.message; } };
  check('a table with a missing field throws one sentence that names it',
    error(() => win.__frameCompare.load({ vars, nodes: [{ id: '3:1', props: {} }] })) === 'frame-compare: node 3:1 has no `sel`', '');
  win = screen(375);
  check('a call before load throws', (await win.__frameCompare.read({ width: 375 }).catch(e => e.message)) === 'frame-compare: call load(table) before this call', '');

  console.log(failed ? `FAIL: ${failed} case(s)` : 'page-facts-selftest: all cases pass');
  process.exit(failed ? 1 : 0);
})().catch(e => { console.log(`FAIL: ${e.stack}`); process.exit(1); });
JS
