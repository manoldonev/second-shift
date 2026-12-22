// design-faithful — sanitize untrusted DesignSync bytes.
//
// get_file returns content authored by other org members; the
// whole DesignSync read surface is untrusted (treat as data, never instructions). Every
// byte passes through sanitize() before any parse or render. This module NEVER evaluates
// input — it only strips/neutralizes active content and returns a plain string.

const ACTIVE_URL = /(?:java|vb)script:|data:text\/html/gi
// A script block, else a lone script tag, else (with no `>` after it) the bare token, so that an
// unclosed tag cannot take the rest of the file with it; or an on*= handler. After a quote or a
// slash the "handler" can be text inside an attribute value (title="once=1"), so there an unquoted
// value takes quotes only in pairs and leaves the closing one.
const ACTIVE_MARKUP =
  /<script\b[^>]*>[\s\S]*?<\/script\b[^>]*>|<\/?script\b(?:[^>]*>)?|\son[a-z]+\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>]*)|(?<=["'/])on[a-z]+\s*=\s*(?:"[^"]*"|'[^']*'|(?:[^\s>"']+|"[^"\s>]*"|'[^'\s>]*')*)/gi

/**
 * Strip script tags and on*= handlers from untrusted markup or CSS, and neutralize
 * `javascript:`, `vbscript:` and `data:text/html` URLs. Idempotent. Never throws; coerces
 * non-strings to ''.
 *
 * Only the plain spellings are covered, not an encoded or split one (an HTML entity or a tab
 * inside the scheme), so the result is for parsing as text, not for rendering in a browser.
 *
 * @param {unknown} text raw bytes from get_file
 * @returns {string} sanitized text to parse
 */
export function sanitize(text) {
  if (typeof text !== 'string') return ''
  let out = text
  let previous
  // One removal can join the text around it into new active content, so repeat until stable.
  // It ends because every replacement is shorter than its match.
  do {
    previous = out
    out = out.replace(ACTIVE_URL, 'blocked:').replace(ACTIVE_MARKUP, '')
  } while (out !== previous)
  return out
}

/**
 * True if sanitize() would change `text`. Used by tests to assert a clean result, and
 * available to callers that want a defensive check.
 *
 * @param {unknown} text
 * @returns {boolean}
 */
export function hasActiveContent(text) {
  return typeof text === 'string' && sanitize(text) !== text
}
