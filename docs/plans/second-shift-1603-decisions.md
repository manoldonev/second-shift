# Decision record — #1603 Fix the 10 open code scanning alerts: CI token permissions and the design handoff sanitizer

Receipt: v6

## Summary

`ci.yml` states the token permissions of every job. `sanitize()` repeats its removal until the text stops changing, and it also covers the forms that it misses today. `hasActiveContent` recognizes everything that `sanitize` removes. Two suites prove it: a new sanitizer suite, and a new check in the workflow suite.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where `ci.yml` states its permissions | One top-level `permissions: contents: read`. The four jobs that have their own block keep it, byte for byte. | user-delegated | intent |
| D-2 | The permissions of `lint-and-selftests` | `permissions: {}` on the job. It has no checkout and reads no token. | user-delegated | intent |
| D-3 | How AC-1 is proven | A new check in `scripts/check-workflows-selftest.sh`. (1) Each job of each file in `.github/workflows` has its own `permissions` or the workflow's. (2) In `ci.yml` no job has a write scope. (3) In `ci.yml` a job that reads `github.token` has its own block. (4) In `ci.yml` a job with no checkout and no `github.token` has `{}`. The check works with both YAML parsers of that suite. It holds no list of job names. | user-delegated | intent |
| D-4 | Which URL forms are blocked | `javascript:`, `vbscript:` and `data:text/html`, in any case, each replaced with `blocked:`. Other `data:` URLs stay. Encoded or split spellings, such as an HTML entity or a tab inside the scheme, are not covered. The function's comment states that limit in place of the promise of a "safe string". | user-delegated | intent |
| D-5 | How the result becomes stable | The whole removal repeats until the string does not change. One removal can build another across kinds, so the loop covers all of them together. Each `replace` that removes text feeds its own result back into itself in the loop. In a chain of calls only the last one does that. So put every removal in one pattern that is last in the chain, or give each its own inner loop. | user-delegated | intent |
| D-6 | Which script tags and handlers are removed | A script block, whose end tag may hold any text before its `>`. Each opening or closing script tag that is left, up to its `>`. With no `>` after it, only the token `<script` or `</script` goes, and the text after it stays. An `on<letters>=` attribute after whitespace, a quote or a slash, also with an empty value. After whitespace, an unquoted value ends at whitespace or `>`, as on main, so quotes inside it go too. After a quote or a slash, it also ends at a quote that has no partner before the next whitespace or `>`, so `title="once=1"` keeps its closing quote. A handler goes with the whitespace before it, as today. A quote or slash before it stays. Departs from AC-5: the ticket said that ordinary markup comes out unchanged, and text such as `title="once=1"` now loses `once=1`. Changed in build: a value that ended at each quote left part of a handler such as `onClick={go('detail')}`, which main removes in full. | user-delegated | intent |
| D-7 | Alert 10, which also names `data:` | Block only HTML `data:` URLs. Write the script schemes as one pattern, `(?:java\|vb)script:`, not as two plain replacements. If alert 10 stays open after the merge, the operator decides. Nobody widens the filter or dismisses the alert. | user-delegated | intent |
| D-8 | Interface of `sanitize.mjs` | The two exports keep their names. Inputs: `sanitize(text)` and `hasActiveContent(text)`, any value, required. Outputs: `sanitize` gives a string, and `''` for a value that is not a string. `hasActiveContent` gives true when `sanitize` would change the text, and false for a value that is not a string. Errors: none — neither throws. | user-delegated | intent |
| D-9 | Where the sanitizer tests go | A new file `lib/sanitize-selftest.mjs` beside the module, run by `design-lib-selftest.sh`. The plan tags this file on AC-2 to AC-5. The three sanitizer tests in `extractor.test.mjs` stay there. | user-delegated | intent |
| D-10 | Why the tests cannot go in `extractor.test.mjs` | The scheduler has no runner for that name, and a tagged file with no runner is red. run: `grep -n '"\*-selftest' .claude/second-shift.config.json` → only `*-selftest.sh` and `*-selftest.mjs` | codebase-derived | fact |
| D-11 | What "unchanged" means for the present fixtures | `stylesCss`, `probeButtonHtml` and `noMarkerHtml` come out byte for byte. `detailJsx` loses only ` onClick={onBack}`, as today. run: `node --input-type=module -e "import {sanitize} from './plugins/design-toolkit/skills/design-faithful/lib/sanitize.mjs'; import {detailJsx as d, stylesCss as s} from './plugins/design-toolkit/skills/design-faithful/fixtures/handoff.mjs'; import {probeButtonHtml as p, noMarkerHtml as n} from './plugins/design-toolkit/skills/design-faithful/fixtures/design-system.mjs'; console.log([s,p,n].every(x=>sanitize(x)===x), sanitize(d)===d.replace(' onClick={onBack}',''))"` → true true | codebase-derived | fact |
| D-12 | Documentation | The `lib/sanitize.mjs` row of the design-faithful README names what is removed now, `vbscript:` included. The header comment of `tools/run-selftests.sh` and the discovery paragraph of `docs/testing.md` say that review-toolkit's shim runs the `*-selftest.mjs` files. Both also name `design-lib-selftest.sh`. | user-delegated | intent |
| D-13 | Which jobs state no permissions today | Five. run: `ruby -ryaml -e 'w=YAML.load_file(".github/workflows/ci.yml"); puts w["jobs"].reject{\|_,j\| j.key?("permissions")}.keys.join(" ")'` → lint selftests-ubuntu lint-and-selftests release-pr-gates selftests-bash32-shard | codebase-derived | fact |
| D-14 | What the token can do today | It is read-only by the repository setting, so no job loses a write that it uses. run: `gh api repos/manoldonev/second-shift/actions/permissions/workflow` → `default_workflow_permissions: read` | codebase-derived | fact |
| D-15 | What the permissions query accepts | A block on the job or on the workflow. run: `gh api -H 'Accept: application/vnd.github.raw' repos/github/codeql/contents/actions/ql/src/Security/CWE-275/MissingActionsPermissions.ql \| grep -c 'getEnclosingWorkflow().getPermissions()'` → 1 | codebase-derived | fact |
| D-16 | What the multi-character query accepts | A `replace` whose own result reaches its receiver again, as in a loop. run: `gh api -H 'Accept: application/vnd.github.raw' repos/github/codeql/contents/javascript/ql/lib/semmle/javascript/security/IncompleteMultiCharacterSanitizationQuery.qll \| grep -c 'not replace.flowsTo(replace.getReceiver+())'` → 1 | codebase-derived | fact |
| D-17 | What the URL scheme query counts | A replaced string that equals `data:`, `javascript:` or `vbscript:`. So `data:text/html` does not count as `data:`. run: `gh api -H 'Accept: application/vnd.github.raw' repos/github/codeql/contents/javascript/ql/src/Security/CWE-020/IncompleteUrlSchemeCheck.ql \| grep -c 'this = "data:" or this = "javascript:" or this = "vbscript:"'` → 1 | codebase-derived | fact |

Options weighed:

- D-1: (a) one top-level block — a new job is read-only by default, and it is what the other workflows do; (b) a block on each of the five jobs — five copies, and a new job can forget it. The agent chose (a) because the ticket directs it.
- D-2: (a) `{}` on the job — the job has no scope that it does not use; (b) the top-level block — one unused read scope, against AC-1. The agent chose (a) because AC-1 says "no more than it uses".
- D-3: (a) No new mechanism: a check in the suite that already parses each workflow — it runs before a push and in CI; it cannot tell whether a scope that a step uses is missing; (b) a list of each job and its scopes — a copy of the file that each edit must repeat; (c) no test, only the review — nothing stops a new job with no block. The agent chose (a) because the rules follow from the file itself.
- D-4: (a) the plain spellings that the ticket names — small, and nothing opens the result in a browser; (b) decode entities and strip control characters first — a parser's work, and it changes ordinary text. The agent chose (a) because the exposure is low and the comment names the limit.
- D-5: (a) repeat until nothing changes — correct for each nesting, and CodeQL's own recommendation; (b) replace with a space so that nothing joins — one pass, but the output of today's fixtures changes; (c) an HTML sanitizer package — a new dependency, which the ticket rules out. The agent chose (a) because it keeps today's output.
- D-6: (a) match anywhere in the text, as today, with more boundaries — JSX works; text such as `"once=1"` in an attribute is also cut; (b) match only inside a tag — JSX has `>` inside attributes, so a simple tag pattern ends too early. The agent chose (a) because the input is also JSX. For a script tag with no `>`: removing the rest of the file would silently drop design tokens, so only the token goes. For the end of an unquoted value: (a) main's rule after whitespace, and quotes only in pairs after a quote or slash — each handler that main removes goes in full, and `title="once=1"` keeps its closing quote; (b) stop at each quote — part of `onClick={go('detail')}` stays; (c) main's rule everywhere — `title="once=1"` loses its closing quote. The build chose (a) because it is the only one that keeps both.
- D-7: (a) one script pattern and the HTML `data:` pattern — it blocks what the ticket names, and the query should find no scheme to compare; (b) also replace each bare `data:` — the query is satisfied, but ordinary images break against AC-5; (c) add a plain `vbscript:` replacement — correct, but the alert stays open for `data:`. The agent chose (a) because it is the only one that is correct and is expected to close the alert.
- D-8: (a) keep both exports, with one meaning for both — no caller changes; (b) No new mechanism: leave `hasActiveContent` as it is — it misses the third and fourth inputs of the ticket. The agent chose (a) because AC-4 needs it.
- D-9: (a) a new `sanitize-selftest.mjs` — the lane can run it; (b) `extractor.test.mjs` — the lane has no runner for it, so the check is red; (c) a new runner in the config — it changes the lane for one file. The agent chose (a) because it needs no config change.
- D-12: (a) edit the three texts — they stay true, wording only; (b) leave them — the README omits `vbscript:` and the two others name one runner of two. The agent chose (a) because this change makes them false.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: the workflow suite fails when a job of a workflow file has no stated permissions, and when a `ci.yml` job has a write scope, reads `github.token` without its own block, or has a scope although it uses no token; it passes on the changed `ci.yml`
AC-2: for each input of the ticket's table, for a script tag nested in a script tag, a handler nested in a handler, a script tag that a removed handler rebuilds, and a scheme that a removed tag rebuilds, the output has no opening or closing script tag, no handler, and no `javascript:`, `vbscript:` or `data:text/html`
AC-3: for each of those inputs, and for `<script src=x` and `<a onclick=>`, a second `sanitize` changes nothing and `hasActiveContent` of the output is false
AC-4: `hasActiveContent` is true for each input of AC-2 before `sanitize`
AC-5: `<div>a</div><script src=x .b{}` keeps ` src=x .b{}`, `stylesCss`, `probeButtonHtml`, `noMarkerHtml` and a `data:image` URL come out byte for byte, `detailJsx` loses only ` onClick={onBack}`, and the contract that `extractContract` gives for the present fixtures is the one that it gives at main

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `sanitize` and `hasActiveContent`, called by the extractor and by sessions | contract (D-8) |
| S-2 | The output lines and exit code of `check-workflows-selftest.sh` | decided (D-3) |
| S-3 | The README row, the runner's comment and `docs/testing.md` | decided (D-12) |
| S-4 | The required CI check names | out-of-scope — no job or check is renamed. |
| S-5 | The alerts on the code scanning page | decided (D-7) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, written today, with five small corrections by this intake. spec-reviewer: implementable, no blocker, two warnings and five notes. The warnings (alert 10 and `data:`, the JSX handler in AC-5) and three notes are in the ticket and the rows. implementability-probe: one blocking guess-point (how much goes with an unclosed script tag, now in D-6), one wording point (now in D-12), and one departure from AC-5 (now marked in D-6 and stated in the ticket).

Split: not triggered. One deliverable of about eight files: the alerts that are open today.

Explore: done. Read `ci.yml` and the other workflows, `check-workflows-selftest.sh`, `sanitize.mjs`, its caller, both parsers, the fixtures and the suites. Read the scheduler's rule for tagged test files. Read the source of the four CodeQL queries. Tried D-4 to D-6 in a scratch file: each ticket input, today's fixture output, and 300000 random strings with no failure.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: none moved. PM-1 was already a post-merge check.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
