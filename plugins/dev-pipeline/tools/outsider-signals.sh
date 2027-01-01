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
# The sign `run` is a change of what runs on a developer's machine or in CI with no further step of a person. It has its
# own rules on paths: a CI file counts also when its name says test, and an instruction file counts when an added line
# runs or fetches something. The folder of a file makes it an instruction file, by the rule of plain-review.sh, whatever a
# name on its path says. A package.json is parsed at the merge base and at the head, because one line of a diff does
# not show its section. One that cannot be parsed at the head gets the sign.
#
# Exit: 0 flagged, with one `<sign> <path>` line for each sign of a file · 1 not flagged, no output · 2 wrong arguments,
# or the diff or the folder rule could not be read. A caller treats 2 as flagged.
set -uo pipefail
usage() { echo "usage: outsider-signals.sh <worktree> <base ref> <head sha>" >&2; exit 2; }
[ $# -eq 3 ] && [ -n "$1" ] && [ -n "$2" ] && [ -n "$3" ] || usage
case "$2$3" in -*) usage ;; esac
export GIT_NO_REPLACE_OBJECTS=1
WT="$1" BASE="$2" HEAD_SHA="$3"
unread() { echo "outsider-signals: the diff of $BASE...$HEAD_SHA could not be read" >&2; exit 2; }
for r in "$BASE" "$HEAD_SHA"; do
  git -C "$WT" rev-parse --verify --quiet "$r^{commit}" >/dev/null 2>&1 || { echo "outsider-signals: cannot read the commit $r" >&2; exit 2; }
done
FROM="$(git -C "$WT" merge-base "$BASE" "$HEAD_SHA" 2>/dev/null)" || unread

changed() { git -C "$WT" -c core.quotePath=false diff --no-ext-diff --no-relative --no-renames --name-only "$@" "$BASE...$HEAD_SHA" -- 2>/dev/null; }
# the C locale, because tr can refuse a name that is no UTF-8
folders="$(changed -z | LC_ALL=C bash "$(dirname "${BASH_SOURCE[0]}")/plain-review.sh" loaded "$WT" "$HEAD_SHA" 2>/dev/null)" \
  || { echo "outsider-signals: cannot read from plain-review.sh which changed files sessions load" >&2; exit 2; }
# without -z, git writes each name in the form that the diff has
names="$(changed)" || unread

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
    sub(/\t$/, "", s); s = bald(s)
    return s == "/dev/null" ? "" : substr(s, 3)
  }
  function bald(s) { return s ~ /^".*"$/ ? substr(s, 2, length(s) - 2) : s }
  # what a change of the file can start: any change, a line of a CI file, or an added line of an instruction file
  function runs(p,   l, text) {
    l = tolower(p); text = l ~ /\.(md|mdx|mdc|markdown|rst|adoc|txt)$/
    if (l ~ /^(\.github\/(workflows|actions)|\.circleci)\// || l ~ /^(\.gitlab-ci\.yml|azure-pipelines\.yml|jenkinsfile)$/) { if (!text) return "ci" }
    if (text && (p in loaded || l ~ /(^|\/)\.(cursor|gemini|codex)\//)) return "text"
    if (p in loaded && loaded[p] == "claude") return "any"
    if (l ~ /(^|\/)\.claude\/pipeline-state\// || l ~ /(^|\/)\.claude\/second-shift\.lock\.json$/) return ""
    if (l ~ /(^|\/)\.claude\/plans\//) return l ~ /(^|\/)(claude|claude\.local|agents)\.md$/ ? "text" : ""
    if (l ~ /(^|\/)(claude|claude\.local|agents|gemini|copilot-instructions)\.md$/ || l ~ /(^|\/)\.cursorrules$/) return "text"
    if (text || l ~ /(^|\/)(tests?|spec|fixtures?|__tests__|__mocks__|__snapshots__|__fixtures__)\//) return ""
    if (l ~ /(^|\/)\.(claude|cursor|gemini|codex)\// || l ~ /(^|\/)(\.npmrc|\.yarnrc\.yml|\.pnpmfile\.cjs|\.mcp\.json)$/ || l ~ /(^|\/)\.vscode\/(tasks|settings|launch|mcp)\.json$/ \
      || l ~ /^(\.husky|\.devcontainer)\// || l ~ /^(\.pre-commit-config\.yaml|lefthook\.yml)$/) return "any"
    return ""
  }
  function ci_code(s) {
    s = substr(s, 2); gsub(/^[ \t]+|[ \t\r]+$/, "", s)
    if (s == "") return 0
    if (tolower(path) !~ /(^|\/)jenkinsfile$|\.(groovy|[cm]?[jt]s)$/) return s !~ /^#/ || s ~ /^#!/
    return !(s ~ /^\/\// || (s ~ /^(\/\*|\*( |\/|$))/ && s !~ /\*\/[ \t]*[^ \t]/))
  }
  function starts(t) {
    if (t ~ /(^|[^a-z0-9_.-])(curl|wget|npx|bunx|uvx|pipx|osascript|base64|eval)([^a-z0-9_-]|$)/) return 1
    if (t ~ /(^|[^a-z0-9_.-])pnpm( +-[^ ]+)* +dlx([^a-z0-9_-]|$)/) return 1
    if (t ~ /(^|[^a-z0-9_.-])(npm|pnpm|yarn|pip[0-9.]*|brew)( +-[^ ]+( +[^- ][^ ]*)?)*( +global)? +(install|i|ci|add|reinstall)([^a-z0-9_-]|$)/) return 1
    if (t ~ /(^|[^a-z0-9_.-])(ba|z|da|k)?sh( +-[^ ]+)* +-[a-z]*c([^a-z]|$)/) return 1
    if (t ~ /(^|[^a-z0-9_.-])node( +-[^ ]+)* +(-[a-z]*e|--eval)([^a-z]|$)/ || t ~ /(^|[^a-z0-9_.-])python[0-9.]*( +-[^ ]+)* +-[a-z]*c([^a-z]|$)/) return 1
    # in a row of a table, a plain bar ends a cell and an escaped one is a pipe
    if (t ~ /^\+[ \t]*\|.*\|[ \t\r]*$/ ? t ~ /\\\|&?[ \t]*(sudo +)?([^ |]*\/)?(env +)?(ba|z|da|k)?sh([^a-z0-9_-]|$)/ : t ~ /\|&?[ \t]*(sudo +)?([^ |]*\/)?(env +)?(ba|z|da|k)?sh([^a-z0-9_-]|$)/) return 1
    return (path in loaded || tolower(path) ~ /(^|\/)\.claude\//) && (t ~ /^\+([ \t]|- )*(hooks|mcpservers|command):/ || t ~ /!`/)
  }
  # an empty or a mode-only change of a file has no --- and +++ lines: its one path stands twice in the first line
  function bare(   q) {
    if (!head) return
    q = first ~ /^"/ ? 1 : 0; path = substr(first, 3 + q, (length(first) - 5 - 4 * q) / 2)
    if (path != "" && runs(path) == "any") sign("run")
  }
  function file(   l) {
    path = new != "" ? new : old; kind = path == "" ? "" : runs(path); if (kind == "any") sign("run")
    skip = path == "" || ignored(path); if (skip) return
    l = tolower(path)
    if (l ~ /controller|guard|middleware|route|resolver|\.dto|auth/ || l ~ /(^|\/)(pages|api)\// || l ~ /(^|\/)page\.[^\/]+$/) sign("path")
  }
  from == "folders" { folder[++n] = $0; next }
  from == "names" { if (folder[++m] != "no") loaded[bald($0)] = folder[m]; next }
  /^diff --git / { bare(); head = 1; first = substr($0, 12); old = new = path = kind = ""; skip = 1; next }
  head && /^--- / { old = name(substr($0, 5)); next }
  head && /^\+\+\+ / { new = name(substr($0, 5)); next }
  /^@@ / { if (head) file(); head = 0; next }
  kind == "ci" && /^[-+]/ && ci_code($0) { sign("run") }
  kind == "text" && /^\+/ && starts(tolower($0)) { sign("run") }
  skip || !/^[-+]/ { next }
  {
    t = tolower($0)
    if (t ~ /^[-+] *@(controller|get|post|put|patch|delete|all|query|mutation|subscription|resolver|sse|subscribemessage)\(/ \
      || t ~ /@[a-z_.]*(route|mapping|\.(get|post|put|patch|delete))\(/ || t ~ /(^|[^a-z0-9_])(app|router|server|fastify|r)\.(get|post|put|patch|delete|all|use|any|route|handlefunc)\(/ \
      || t ~ /handlefunc\(|\[http(get|post|put|patch|delete)|getserversideprops|publicprocedure|use server/ || $0 ~ /export +(async +)?(function|const) +(GET|POST|PUT|PATCH|DELETE)([^A-Za-z0-9_]|$)/) sign("route")
    if (t ~ /@(public|roles)([^a-z0-9_]|$)|useguards|skipauth|allowanonymous|app_guard|useglobalguards|permission|(^|[^a-z])roles([^a-z]|$)|user_?role|is_?admin|is_?public|is_?authenticated|authorize|require_?(auth|login|role|admin|user)|login_required|row level security|create policy/) sign("access")
    if (t ~ /token|secret|signature|jsonwebtoken|jwt|hmac|timingsafeequal|api_?key|session|cookie|password|bearer|authorization/) sign("credential")
    if (t ~ /tenant|org_?id|organi[sz]ation_?id|workspace_?id/) sign("tenant")
    if (t ~ /webhook/) sign("webhook")
    if (t ~ /send_?(mail|email|invit|sms)|invite|invitation|nodemailer|sendgrid|mailgun|twilio|stripe|paypal|payment|refund|httpservice\.|httpclient|axios|fetch\(|requests\.(get|post|put|patch|delete)\(/) sign("effect")
    if (t ~ /limit:|\.limit\(|rate_?limit|throttl|page_?size|upload|multipart|multer/) sign("limit")
    if (t ~ /\$queryraw|\$executeraw|\.query\(|\.raw\(|\$where|aggregate\(|innerhtml|v-html|html_safe|mark_safe|render_template_string|new regexp\(|child_process|sendfile\(|readfile|createreadstream|path\.join\(|new url\(|redirect\(/) sign("input")
  }
  END { bare() }
  ' from=folders <(printf '%s\n' "$folders") from=names <(printf '%s\n' "$names") from=diff -)" || unread

new_package() { # new_package <path>: 0 when the head adds a package, a source for one or an install script, or cannot be parsed
  local was now
  now="$(git -C "$WT" cat-file blob "$HEAD_SHA:$1" 2>/dev/null)" || return 0
  was="$(git -C "$WT" cat-file blob "$FROM:$1" 2>/dev/null | jq -cs 'if length == 1 and (.[0] | type) == "object" then .[0] else {} end' 2>/dev/null)"
  jq -es --argjson was "${was:-"{}"}" '
    def part($o; $k): $o[$k] | if type == "object" then . else {} end;
    def text: if type == "string" then gsub("^\\s+|\\s+$"; "") else "" end;
    def own: test("^(workspace|file|link|portal):");
    def alias: capture("^npm:(?<name>@?[^@]+)(@(?<version>.+))?$") // {name: null, version: null};
    def moving: . == "latest" or . == "*";
    def source($old):
      if startswith("npm:") then (alias as $a | ($old | alias) as $b | $a.name != $b.name or ($a.version == null) or ($a.version | moving))
      else moving or test("^[a-z][a-z0-9+.-]*://"; "i") or test("^(git|github|gitlab|bitbucket|gist):"; "i") or test("^[\\w.-]+@[\\w.-]+:") or test("^[\\w-][\\w.-]*/[^\\s]+$") end;
    if length != 1 or (.[0] | type) != "object" then true else .[0] as $now
      | any("dependencies", "devDependencies", "optionalDependencies"; . as $k | part($was; $k) as $old
          | any(part($now; $k) | to_entries[]; (.value | text) as $v
              | if .key as $n | $old | has($n) then .key as $n | ($old[$n] | text) as $o | $v != $o and ($v | own | not) and ($v | source($o))
                else $v | own | not end))
        or any("preinstall", "install", "postinstall", "prepare"; . as $k | part($now; "scripts")[$k] as $s | $s != null and $s != part($was; "scripts")[$k])
    end' <<<"$now" >/dev/null 2>&1
  [ $? -ne 1 ]
}
packages="$(git -C "$WT" -c core.quotePath=false diff --no-ext-diff --no-relative --no-renames --name-only --diff-filter=d "$BASE...$HEAD_SHA" -- ':(top,icase,glob)**/package.json' 2>/dev/null)" || unread
while IFS= read -r p; do
  case "/$p" in '/'|*/test/*|*/tests/*|*/spec/*|*/fixture/*|*/fixtures/*|*/__tests__/*|*/__mocks__/*|*/__snapshots__/*|*/__fixtures__/*) continue ;; esac
  case $'\n'"$signs"$'\n' in *$'\n'"run $p"$'\n'*) continue ;; esac
  new_package "$p" && signs="${signs:+$signs$'\n'}run $p"
done <<<"$packages"
[ -n "$signs" ] || exit 1
printf '%s\n' "$signs"
