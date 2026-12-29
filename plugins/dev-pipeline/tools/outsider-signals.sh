#!/usr/bin/env bash
# outsider-signals.sh — flags a PR whose diff shows a sign of a change to what an outsider can do. An outsider is anyone
# who lacks the privilege that an action needs. run.sh and the manual /dev-pipeline:review start the outsider session on
# a flagged PR.
#
# Usage:
#   outsider-signals.sh <worktree> <base ref> <head sha>
#
# It reads `git diff <base>...<head>`. A sign is in the path of a changed file, or in an added or a removed line. A
# renamed file counts as removed and added. Docs, tests and lock files do not count. The list is wide, and it matches a
# part of a word. A form that it does not know is not flagged: that is an accepted limit.
#
# Exit: 0 flagged, with one `<sign> <path>` line for each sign of a file · 1 not flagged, no output · 2 wrong arguments,
# or the diff could not be read. A caller treats 2 as flagged.
set -uo pipefail
usage() { echo "usage: outsider-signals.sh <worktree> <base ref> <head sha>" >&2; exit 2; }
[ $# -eq 3 ] && [ -n "$1" ] && [ -n "$2" ] && [ -n "$3" ] || usage
case "$2$3" in -*) usage ;; esac
export GIT_NO_REPLACE_OBJECTS=1
WT="$1" BASE="$2" HEAD_SHA="$3"
for r in "$BASE" "$HEAD_SHA"; do
  git -C "$WT" rev-parse --verify --quiet "$r^{commit}" >/dev/null 2>&1 || { echo "outsider-signals: cannot read the commit $r" >&2; exit 2; }
done

# each option is one that a machine's git config or attributes file could set another way
# shellcheck disable=SC2016  # an awk program, not shell
signs="$(git -C "$WT" -c core.quotePath=false diff --no-ext-diff --no-textconv --no-color --text --no-relative --no-renames \
    --diff-algorithm=myers --submodule=short -U0 --src-prefix=a/ --dst-prefix=b/ "$BASE...$HEAD_SHA" -- 2>/dev/null \
  | LC_ALL=C awk '
  function sign(s) { if (!((s, path) in seen)) { seen[s, path] = 1; print s " " path } }
  function ignored(p,   l) {
    l = tolower(p)
    if (l ~ /\.(md|mdx|markdown|rst|adoc|txt)$/) return 1
    if (l ~ /(^|\/)(package-lock\.json|npm-shrinkwrap\.json|packages\.lock\.json|pnpm-lock\.ya?ml|bun\.lockb|go\.sum|gradle\.lockfile|package\.resolved|\.terraform\.lock\.hcl|[^\/]+\.lock)$/) return 1
    if (l ~ /(^|\/)(__tests__|__mocks__|__snapshots__|e2e|cypress)\//) return 1
    if (l ~ /[._-](test|tests|spec|e2e|e2e-spec|selftest|stories)\.[^\/]+$/ || l ~ /(^|\/)(test_[^\/]*|conftest)\.py$/ || p ~ /Tests?\.(java|kt|cs|php|swift)$/) return 1
    # a product can have a page or a route named test
    if (l ~ /(^|\/)(tests?|spec)\//) return l !~ /(^|[\/._-])(route|page|controller|resolver|guard|middleware)\.[^\/]+$/ && l !~ /(^|\/)pages\/(.*\/)?(tests?|spec)\//
    return 0
  }
  function name(s) {
    sub(/\t$/, "", s); if (s ~ /^".*"$/) s = substr(s, 2, length(s) - 2)
    return s == "/dev/null" ? "" : substr(s, 3)
  }
  function file(   l) {
    path = new != "" ? new : old; skip = path == "" || ignored(path); if (skip) return
    l = tolower(path)
    if (l ~ /controller|guard|middleware|route|resolver|\.dto|auth/ || l ~ /(^|\/)(pages|api)\// || l ~ /(^|\/)page\.[^\/]+$/) sign("path")
  }
  /^diff --git / { head = 1; old = new = path = ""; skip = 1; next }
  head && /^--- / { old = name(substr($0, 5)); next }
  head && /^\+\+\+ / { new = name(substr($0, 5)); next }
  # an empty or a mode-only change of a file has no --- and +++ lines
  /^@@ / { if (head) file(); head = 0; next }
  skip || !/^[-+]/ { next }
  {
    t = tolower($0); plus = /^\+/
    if (plus && (t ~ /^\+ *@(controller|get|post|put|patch|delete|all|query|mutation|subscription|resolver|sse|subscribemessage)\(/ \
      || t ~ /@[a-z_.]*(route|mapping|\.(get|post|put|patch|delete))\(/ || t ~ /(^|[^a-z0-9_])(app|router|server|fastify|r)\.(get|post|put|patch|delete|all|use|any|route|handlefunc)\(/ \
      || t ~ /handlefunc\(|\[http(get|post|put|patch|delete)|getserversideprops|publicprocedure|use server/ || $0 ~ /export +(async +)?(function|const) +(GET|POST|PUT|PATCH|DELETE)([^A-Za-z0-9_]|$)/)) sign("route")
    if (t ~ /@(public|roles)([^a-z0-9_]|$)|useguards|skipauth|allowanonymous|app_guard|useglobalguards|permission|(^|[^a-z])roles([^a-z]|$)|user_?role|is_?admin|is_?public|is_?authenticated|authorize|require_?(auth|login|role|admin|user)|login_required|row level security|create policy/) sign("access")
    if (t ~ /token|secret|signature|jsonwebtoken|jwt|hmac|timingsafeequal|api_?key|session|cookie|password|bearer|authorization/) sign("credential")
    if (t ~ /tenant|org_?id|organi[sz]ation_?id|workspace_?id/) sign("tenant")
    if (t ~ /webhook/) sign("webhook")
    if (plus && t ~ /send_?(mail|email|invit|sms)|invite|invitation|nodemailer|sendgrid|mailgun|twilio|stripe|paypal|payment|refund|httpservice\.|httpclient|axios|fetch\(|requests\.(get|post|put|patch|delete)\(/) sign("effect")
    if (t ~ /limit:|\.limit\(|rate_?limit|throttl|page_?size|upload|multipart|multer/) sign("limit")
    if (plus && t ~ /\$queryraw|\$executeraw|\.query\(|\.raw\(|\$where|aggregate\(|innerhtml|v-html|html_safe|mark_safe|render_template_string|new regexp\(|child_process|sendfile\(|readfile|createreadstream|path\.join\(|new url\(|redirect\(/) sign("input")
  }
  ')" || { echo "outsider-signals: the diff of $BASE...$HEAD_SHA could not be read" >&2; exit 2; }
[ -n "$signs" ] || exit 1
printf '%s\n' "$signs"
