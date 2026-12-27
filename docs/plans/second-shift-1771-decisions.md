# Decision record — #1771 Shorter docs, once the code cuts are in

Receipt: v8

## Summary

The docs get shorter, and no page repeats another. Four pages go, five pages get short, and one new page lists what second-shift installs. The build starts from a main that holds #1755 to #1757 and #1760 to #1770. Those tickets change the same pages first. So find each place by its topic, not by a line number or by today's text. When an earlier ticket removed a place already, skip it.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The eight items under the ticket's "What goes". The three pages under "What stays" stay. | user-answered | intent |
| D-2 | The three archive pages | The build only deletes `docs/skill-bases.md`, `docs/context-model.md` and `docs/consumer-eval.md`. The calling session copies them before the launch. The PR body says that the copies exist outside this repo, and does not say where. | user-delegated | intent |
| D-3 | How the build judges a statement | Before it writes a page, it reads the code or the skill that the page describes. A statement that the code does not show goes. This holds for each page that this ticket rewrites. | user-delegated | intent |
| D-4 | Other pages | They change only where a pointer or a statement becomes false. These are at least `README.md`, `docs/team-rollout.md`, `docs/migrations/README.md`, `docs/pipeline-manifesto.md`, `docs/live-render.md`, the onboard skill, `doctor` and the tracker readme in dev-pipeline. | user-delegated | intent |
| D-5 | What moves from `docs/extending.md` | To the top of `docs/extension-points.md`: the one rule, the test "could it make a red run green", and the two config keys that may subtract. Then the decision table, without the companion pack and without references to sections. Everything else goes, except the facts of D-6. | user-delegated | intent |
| D-6 | Facts of `docs/extending.md` that must survive | In the table's row on an own reviewer: the agent file's place, the bare name in `reviewers.add`, and that its own `model:` is not read. It runs at the `code` tier unless `reviewers.modelOverrides` names it. The lane never starts it, so a domain rule for the lane goes in `review-context.md`. In the row on an own check: it runs after the built-in checks, it blocks, and a build command fits here. | user-delegated | intent |
| D-7 | The two lines of the context model | Something that differs between repos as a value is config. Something that differs as prose (why, how, gotchas) is an extension file. They stand under the decision table. | user-delegated | intent |
| D-8 | What `docs/extension-points.md` must keep | The table of extension files, and the headings "Authoring the review-context surface", "Authoring the intake-context surface" and "Authoring the qa-context surface" with their templates. Onboarding downloads this page and looks for them. The words "the extending.md axiom" become "the one rule above". | user-delegated | intent |
| D-9 | Size of `docs/testing.md` | About 120 lines and at most 16,000 bytes. Its headings are free, except "How the sweep runs", because `CLAUDE.md` links to it. | user-delegated | intent |
| D-10 | What `docs/testing.md` must hold | One line or a short paragraph for each: how to run the sweep and clean up after a killed one, a tier map of one line per tier, and each rule under "The rules that matter" that still has a subject. The two rules on a skipped oracle. The two dead surfaces that the script cannot trace. When to share a text and when to use a lockstep marker, and that deleting both markers goes unseen. How to use the runtime shim, with its traps. A configured check runs without the scheduler's own variables. | user-delegated | intent |
| D-11 | The declined couplings | One line for each: the two sides, and what guards them instead. A coupling with a side that no longer exists gets no line. The line on the receipt vocabulary also says: change the intake prose and `ledger-lint.sh` together, and lint a receipt written from the prose. | user-delegated | intent |
| D-12 | What leaves `docs/testing.md` | The adversarial recipe, the history behind each rule, measured times, and the explanations of tools that explain themselves in their header. | user-delegated | intent |
| D-13 | The form of `v2-to-v3.md` | A short opening and one table, "Removed" and "What to do". The file name stays, because messages name it. The before and after example goes. | user-delegated | intent |
| D-14 | The rows of that table | One row for each config key that the page names on main at the time of the build. Rows also for the removed things outside the config: the old CI job with its files and its required check, the `LANE_*` variables, the override file, and audit-toolkit. No other page tells a repo about these. | user-delegated | intent |
| D-15 | Warnings that stay in a cell | `paths.runtimeData`: move the data out of the worktree before the update, else it is deleted. `tracker.bot`: let runs end first, use `--resume` after `claimed-elsewhere`, and delete the wrapper, its key and its cache files. `topology`: with several `commands` ids, one must match the checkout. `liveRender.cwd`: the `design` block moves to the repo that has the harness. | user-delegated | intent |
| D-16 | `docs/migrations/README.md` | Its rule on the form of a migration page says: one table row for each removed key. It no longer asks for an example or for a section on each dead key. Its entry on `v2-to-v3.md` no longer names parts. | user-delegated | intent |
| D-17 | What replaces "Manual install" | About 15 lines under a heading of its own: the minimal config, and that `/second-shift:onboard` is the supported way in. Also the install line of audit-toolkit, and that a `baseBranch` other than the default branch leaves tickets and labels to close by hand. The support statement on a review-only install goes. | user-delegated | intent |
| D-18 | What must stay in `docs/onboarding.md` | "Pinning a release" with its example of a `ref`, because `derive-release.sh` rewrites that line. The opening no longer promises a manual path at the end. | user-delegated | intent |
| D-19 | The page that lists what installs | A new `docs/inventory.md`, about 45 lines. For each plugin: each skill by name with a few words, its agents as a group, and its hooks with what they check and when. It also says what a lane run writes and starts, and what the optional unclaim workflow may write. | user-delegated | intent |
| D-20 | What `SECOND-SHIFT.md` keeps | About 15 lines: where the plugins come from, that they run with your privileges, and the link to the inventory. Also the install command that the session-start message points to, how to opt out, which plugins `dev-pipeline` needs, and the own branch prefix. The template and this repo's copy change together. | user-delegated | intent |
| D-21 | The address of that link | `https://github.com/manoldonev/second-shift/blob/{{REF}}/docs/inventory.md`, with the ref that the repo follows. `{{PLUGIN_LIST}}` and the step that strips the design section leave the onboard skill. An older release has no such page. For a repo pinned to one, onboard links to `plugins/second-shift/templates/consumer/SECOND-SHIFT.md` at the same ref, which holds the full list of that release. Changed in build: the review showed that a repeated onboard on an older pin replaced a working list with a dead link. | user-delegated | intent |
| D-22 | Whether such an address works for `stable` | Yes. run: `curl -sI https://github.com/manoldonev/second-shift/blob/stable/docs/privacy.md` → HTTP/2 200 | codebase-derived | fact |
| D-23 | Texts that say the inventory is in the file | They send the reader to the file and the page that it links to. This includes the message in the CONTRIBUTING snippet, whose step 1 reads both. The two messages in `doctor` say `(see .claude/SECOND-SHIFT.md)`, and the present case in its suite follows. | user-delegated | intent |
| D-24 | What `docs/privacy.md` must say | At most 6,000 bytes. One line for each feature that reads or sends something: what it reads, what goes to Claude or another service, what stays on disk, and a link to its skill. Retention, the terms of Claude and the contact stay. The page keeps its name, because the plugin manifest gives its address. | user-delegated | intent |
| D-25 | Sentences that the privacy page must keep | Masking has limits, so a digest can still hold a name or a secret. The hooks guard against mistakes and are no security boundary. The sweep opens the sessions of every project. The Playwright Extension gives a connected client the cookies of the whole browser. Shakedown can load your app's credentials and read its records. The agents of `patterns` are held by an instruction, not by a guard. | user-delegated | intent |
| D-26 | What leaves `CLAUDE.md` | Each explanation that `docs/releasing.md` or `docs/testing.md` holds after this change. A rule stays, and so does an explanation that no doc holds. Then no fact is lost between the two. The line on consumer evaluation goes, and the words on the adversarial recipe go. | user-delegated | intent |
| D-27 | What must stay in `CLAUDE.md` | Each rule that main has at the time of the build, the earlier tickets' additions too. That includes who queues, the list of what counts as noticed, the commands under "Verification", and the 2-minute limit with its `nohup` form. The heading "A change that people notice lands with a test" stays, because `docs/testing.md` links to it. | user-delegated | intent |
| D-28 | `docs/pipeline-manifesto.md` | Only the sentence that points to `skill-bases.md` goes. | user-delegated | intent |
| D-29 | Files in the subfolders of `.claude/` | The build edits none. The `writing-tests` skill calls `docs/testing.md` the full version of the tier map, and D-10 keeps a map there. run: `git grep -nE 'extending\|skill-bases\|context-model\|consumer-eval' -- .claude` → no output | codebase-derived | fact |
| D-30 | Old records and the changelog | Nothing in `docs/plans/` changes. The earlier records are history, and none links to these pages. run: `grep -rlE '\]\([^)]*(extending\|skill-bases\|context-model\|consumer-eval\|v2-to-v3\|testing)[.]md' docs/plans` → no output | codebase-derived | fact |
| D-31 | What comes | No script, no test file and no check in the repo. The commands under "Checks" run for this ticket only. When a page needs more than this record names, the build stops and says so in the PR body. | user-delegated | intent |
| D-32 | PR title and trailer | `docs(second-shift,dev-pipeline): shorter docs, and one page lists what second-shift installs`. Not breaking, because no repo has to act. The `Changelog:` entry says that a new or repeated onboard writes a shorter `SECOND-SHIFT.md` with a link, with `Migration: none.` | user-delegated | intent |
| D-33 | Migration note | The v21.0.0 entry already says that a repo's copy of the inventory is out of date. It now says that a repeated onboard replaces the copy with a link. No other note comes. | user-delegated | intent |

Options weighed:

- D-1: (a) all eight items — each topic has one page; (b) a part of them — the copies drift on. The operator (user-answered) chose (a) because they approved the plan with two exceptions, and neither one is this. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) the build only deletes — it cannot reach the archive; (b) the build copies too — a lane session writes outside its worktree. The agent (user-delegated) chose (a) because the calling session makes the copies.
- D-3: (a) read the code first — the page is true on that day; (b) shorten today's sentences — eleven tickets made some of them false. The agent (user-delegated) chose (a) because the ticket asks for pages that match the code.
- D-4: (a) only false places — the diff stays readable; (b) shorten those pages too — the ticket does not name them. The agent (user-delegated) chose (a) because of the rule on surgical changes.
- D-5: (a) the rule and the table — one page answers both questions; (b) the worked examples too — they repeat the config guide. The agent (user-delegated) chose (a) because the ticket names these two.
- D-6: (a) carry the facts in the table rows — they stand nowhere else; (b) let them go — a repo sets a `model:` that nothing reads. The agent (user-delegated) chose (a) because it costs two sentences.
- D-7: (a) value or prose — it decides where a thing goes; (b) the rule on which layer reads which — it needs the table of layers. The agent (user-delegated) chose (a) because it is true without the rest of that page.
- D-8: (a) keep the three headings — onboarding goes on working; (b) free headings — an installed onboard skill finds no template. The agent (user-delegated) chose (a) because released versions read this page.
- D-9: (a) lines and bytes — long lines do not get around it; (b) lines only — the size that a session pays for can stay. The agent (user-delegated) chose (a) because the ticket gives the 120 lines.
- D-10: (a) name each topic — a rule cannot get lost unseen; (b) leave the choice to the build — the review cannot tell a cut from a loss. The agent (user-delegated) chose (a) because some of these rules stand nowhere else.
- D-11: (a) a line only for a live coupling — the list stays true; (b) a line for each present entry — some name files that are gone. The agent (user-delegated) chose (a) because the pages must match the code.
- D-12: (a) drop the recipe — it is a procedure that no later run is known for; (b) keep it in short form — more text on a page of rules. The agent (user-delegated) chose (a) because the ticket asks for rules.
- D-13: (a) keep the name — installed versions print it; (b) a shorter name — old messages lead nowhere. The agent (user-delegated) chose (a) because it costs nothing.
- D-14: (a) also rows for things outside the config — still one table; (b) config keys only — a repo with the old required check has every pull request blocked and no page that says why. The agent (user-delegated) chose (a) because `doctor` stops reporting them too.
- D-15: (a) keep the four warnings — no data is lost on an upgrade; (b) one plain "delete it" — ignored data goes with the worktree. The agent (user-delegated) chose (a) because each is what to do.
- D-16: (a) change the rule — the page and the rule agree; (b) leave it — the rule asks for an example that the page does not have. The agent (user-delegated) chose (a) because the page would break its own contract.
- D-17: (a) four facts — the ones that are not about a manual install or that a person needs; (b) the config alone — nobody learns why a ticket stays open. The agent (user-delegated) chose (a) because it is four sentences.
- D-18: (a) keep the pin section — the release goes on rewriting it; (b) remove it with the rest — the rewrite then does nothing and reports nothing. The agent (user-delegated) chose (a) because the ticket names only the manual path.
- D-19: (a) a page of its own — the link leads to exactly the list; (b) a part of the privacy page — that page must be short; (c) a part of `README.md` — it grows by 45 lines. The agent (user-delegated) chose (a) because the ticket says one page.
- D-20: (a) keep no line on hooks in the file — no copy can go stale; (b) keep a summary — the same copy that the ticket removes. The agent (user-delegated) chose (a) because the ticket says that the file links to the page.
- D-21: (a) the followed ref, and for a release without the page the template of that release — each reader sees the list of the release that the repo follows; (b) the followed ref only — the link is dead on each older pin; (c) always `main` — it can list what is not released yet; (d) leave the present file on an older pin — a repo without the file, or with a stale one, gets no right list. The build chose (a) because every release that ships onboard also ships that template with its list.
- D-23: (a) change each text — no message promises a list that is not there; (b) leave them — a reader looks for the list in vain. The agent (user-delegated) chose (a) because the ticket covers shipped messages.
- D-24: (a) one line for each feature — a person can still consent; (b) one general paragraph — it hides who sends what. The agent (user-delegated) chose (a) because teams read this page before they install.
- D-25: (a) six sentences — the risks that a person would not expect; (b) the two that the ticket names — the other four then stand nowhere in the docs. The agent (user-delegated) chose (a) because it costs four short sentences.
- D-26: (a) drop only what a doc holds — it is the ticket's own rule; (b) cut to a number of lines — a rule can go to reach the number. The agent (user-delegated) chose (a) because each session reads this file.
- D-27: (a) name what stays — the review can check it; (b) leave it open — a cut rule is easy to miss. The agent (user-delegated) chose (a) because a lost rule changes how sessions work.
- D-28: (a) one sentence — the page stays as the ticket says; (b) also shorten the page — the ticket keeps it. The agent (user-delegated) chose (a) because only the pointer is dead.
- D-31: (a) checks for this ticket only — nothing new to maintain; (b) a link checker in the repo — a new check with no failure behind it. The agent (user-delegated) chose (a) because the epic allows no such check.
- D-32: (a) `docs` — the change is text; (b) `feat` — it claims a new capability. The agent (user-delegated) chose (a) because CLAUDE.md asks for the honest verb.
- D-33: (a) change the present sentence — one place speaks of the copy; (b) a new bullet — two entries on one file. The agent (user-delegated) chose (a) because it is shorter.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. The commands under "Checks" prove its first line. The review reads each changed page against the code for its second line.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `docs/extension-points.md` | decided (D-5, D-6, D-8) |
| S-2 | `docs/testing.md` | decided (D-10, D-11) |
| S-3 | `docs/migrations/v2-to-v3.md`, reached from a lint message | decided (D-13, D-14, D-15) |
| S-4 | `docs/onboarding.md` | decided (D-17, D-18) |
| S-5 | `docs/privacy.md`, reached from the plugin manifest | decided (D-24, D-25) |
| S-6 | `docs/inventory.md` | decided (D-19) |
| S-7 | `.claude/SECOND-SHIFT.md` in a consumer repo | decided (D-20, D-21) |
| S-8 | The two messages in `doctor` on a turned-off plugin | decided (D-23) |
| S-9 | The CONTRIBUTING snippet that onboard prints | decided (D-23) |
| S-10 | A snippet that a repo pasted earlier | out-of-scope — it still works, because it reads a file that then links to the page |

## Checks

- python3 -c 'import re,os,subprocess as s;R=lambda f:re.sub(r"(?ms)^\s*(\x60{3,}).*?^\s*\1","",open(f).read());G=lambda f:{re.sub(r"[^\w\- ]","",h.lower()).strip().replace(" ","-") for h in re.findall(r"(?m)^#+ (.+)$",R(f))};B=[(f,l) for f in s.check_output(["git","ls-files","*.md"],text=True).split() if os.path.exists(f) and not re.match(r"docs/plans/|CHANGELOG|.*(/evals/|fixtures)",f) for l in re.findall(r"\]\(([^)\s:]+)\)",R(f)) for p,_,a in [l.partition("#")] for q in [os.path.normpath(os.path.join(os.path.dirname(f),p)) if p else f] if not os.path.exists(q) or (a and q.endswith(".md") and a not in G(q))];print(B);exit(len(B)>0)'
- test -z "$(git grep -lE 'extending\.md|skill-bases|context-model|consumer-eval|[Cc]ompanion[- ]pack|\{\{PLUGIN_LIST' -- . ':!CHANGELOG.md' ':!docs/plans')"
- test "$(wc -c < docs/testing.md)" -le 16000 && test "$(wc -c < docs/privacy.md)" -le 6000
- for s in plugins/*/skills/*/; do grep -qF "$(basename "$s")" docs/inventory.md || { echo "not listed: $s"; exit 1; }; done
- for k in topology stageParams webComponentGlobs requiredLabels planFilePattern formatGlob inertPattern grillWaivers gates lintAutofixes tolerancePx liveRender.cwd reviewers.default pipelineStateDir tracker.bot runtimeData run.maxRounds LANE_ second-shift-ci 'second-shift evidence' audit-toolkit; do grep -qF -- "$k" docs/migrations/v2-to-v3.md || { echo "not listed: $k"; exit 1; }; done

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with 2 blockers and 10 other findings. D-4 to D-8, D-10, D-14 to D-29 and the checks settle them. No implementability-probe, because the ticket has no AC block.

Split: not split. One removal with one approval, all of it text, and it fits one build session.

Explore: done. Read each page that changes, each caller of it, and the receipts of the earlier tickets, on main at `2bb588a8`. Ran each check there and on a copy with two pages and one heading removed.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge criterion

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
