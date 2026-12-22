// design-faithful — sanitizer test suite. Run: node sanitize-selftest.mjs

import { test } from 'node:test'
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'

import { sanitize, hasActiveContent } from './sanitize.mjs'
import { extractContract } from './extractor.mjs'
import { PROJECT_TYPES } from './contract-types.mjs'

import { stylesCss, detailJsx, screenshots } from '../fixtures/handoff.mjs'
import { probeButtonHtml, noMarkerHtml } from '../fixtures/design-system.mjs'

// Stated apart from sanitize.mjs: hasActiveContent shares its patterns, so it cannot vouch for them.
const ACTIVE = {
  'script tag': /<\/?script\b/i,
  'event handler': /[\s"'/]on[a-z]+\s*=/i,
  'script or HTML data URL': /javascript:|vbscript:|data:text\/html/i
}

// [name, input, sanitized]
const HOSTILE = [
  ['script tag nested in a script tag', '<scr<script>ipt>alert(1)', 'alert(1)'],
  ['script tag nested two deep', '<scr<scr<script>ipt>ipt>alert(1)', 'alert(1)'],
  ['script end tag nested in an end tag', '</scr</script>ipt>after', 'after'],
  ['end tag with text before its >', '<script>alert(1)</script\t\n bar>after', 'after'],
  ['end tag alone', 'a</script>b', 'ab'],
  ['upper-case script block', '<SCRIPT>alert(1)</SCRIPT>after', 'after'],
  ['handler after a slash', '<img/onerror=alert(1)>', '<img/>'],
  ['handler after a quote', '<img src="x"onerror="alert(1)">', '<img src="x">'],
  ['two handlers with nothing between', '<a onclick="x"onfocus=y>', '<a>'],
  ['handler nested in a handler', '<a onc onclick="x"lick=y>', '<a>'],
  ['handler with an empty value', '<a onclick=>', '<a>'],
  ['unquoted value with one quote', '<a onclick=x"y>', '<a>'],
  ['unquoted value with a quoted argument', '<a onclick=alert("x")>', '<a>'],
  ['JSX handler with a quoted argument', "<button onClick={go('detail')}>", '<button>'],
  ['JSX handler with a space in its argument', '<b onClick={go("a b")}>', '<b b")}>'],
  ['quoted argument, handler after a slash', '<img/onerror=alert("x")>', '<img/>'],
  ['quoted argument, handler after a quote', '<img src="x"onerror={go(\'y\',"z")}>', '<img src="x">'],
  ['script tag that a removed handler rebuilds', '<scr onx="1"ipt>alert(1)', 'alert(1)'],
  ['scheme that a removed tag rebuilds', '<a href="java<script>script:x">', '<a href="blocked:x">'],
  ['scheme that a removed handler rebuilds', '<a href="data: onx=\'1\'text/html,x">', '<a href="blocked:,x">'],
  ['vbscript URL', '<a href="vbscript:x">', '<a href="blocked:x">'],
  ['javascript URL in mixed case', '<a href="JavaScript:x">', '<a href="blocked:x">'],
  ['HTML data URL', '<a href="data:text/HTML,x">', '<a href="blocked:,x">'],
  ['script tag with no >', '<div>a</div><script src=x .b{}', '<div>a</div> src=x .b{}'],
  ['script end tag with no >', 'a</script b', 'a b'],
  ['handler text inside an attribute value', '<i title="once=1">', '<i title="">'],
  ['handler text before another attribute', '<i title="once=1" class="b"/>', '<i title="" class="b"/>'],
  ['handler text in a self-closing tag', '<i title="once=1"/>', '<i title=""/>']
]

for (const [name, input, expected] of HOSTILE) {
  test(`hostile: ${name}`, () => {
    const out = sanitize(input)
    assert.equal(out, expected)
    for (const [kind, re] of Object.entries(ACTIVE)) assert.doesNotMatch(out, re, `${kind} left`)
    assert.equal(sanitize(out), out, 'a second pass changes nothing')
    assert.equal(hasActiveContent(input), true, 'input is active')
    assert.equal(hasActiveContent(out), false, 'output is not active')
  })
}

test('content without active parts comes out byte for byte', () => {
  const image = '<img src="data:image/png;base64,iVBORw0KGgo=">.a{background:url(data:image/svg+xml,x)}'
  const near = '<p class="on">description: once, javascript, version=1</p><scripture>x</scripture>'
  for (const text of [stylesCss, probeButtonHtml, noMarkerHtml, image, near, '']) {
    assert.equal(sanitize(text), text)
    assert.equal(hasActiveContent(text), false)
  }
})

test('a JSX screen loses only its handler', () => {
  assert.equal(sanitize(detailJsx), detailJsx.replace(' onClick={onBack}', ''))
})

test('a value that is not a string is empty and not active', () => {
  for (const v of [null, undefined, 42, {}, ['<script>']]) {
    assert.equal(sanitize(v), '')
    assert.equal(hasActiveContent(v), false)
  }
})

// Digests of the contracts these fixtures gave under the one-pass sanitizer. An intended extractor
// change replaces them.
test('the extractor gives the recorded contract for each fixture bundle', () => {
  const digest = (contract) => createHash('sha256').update(JSON.stringify(contract)).digest('hex')
  const project = extractContract({
    projectType: PROJECT_TYPES.PROJECT,
    files: {
      css: [{ path: 'styles.css', text: stylesCss }],
      screens: [{ path: 'screens/detail.jsx', text: detailJsx }],
      screenshots
    }
  })
  assert.equal(digest(project), 'c6bcb0adba014a52e09c4987a519ebd0ca8b69350d98f7372efd83b1e78d1281')
  const system = extractContract({
    projectType: PROJECT_TYPES.DESIGN_SYSTEM,
    files: {
      components: [
        { path: 'components/probe-button/index.html', text: probeButtonHtml },
        { path: 'components/no-marker/index.html', text: noMarkerHtml }
      ]
    }
  })
  assert.equal(digest(system), '82d00c1a7734c1099eb9ad4113c869055d25620d390338d455a4170602449389')
})
