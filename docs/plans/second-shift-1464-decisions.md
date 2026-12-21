# Decision record — #1464 The review handles four kinds of PR from one prompt set

Receipt: v6

## Summary

review-lead tells four kinds of PR apart: a lane PR, a PR with a second-shift record, an OpenSpec PR and a PR with no spec. It checks completeness against the ticket first, then against the kind's own documents. It finds the ticket key on the PR when the invocation names none. It says on its `Not reviewed:` line when no ticket exists. The lane is unchanged.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which session gains the four-kind handling | review-lead only. `run.sh`, `/dev-pipeline:review`, `pass-1-review.md`, `plain-review.md` and `plain-review.sh` stay unchanged. The 35 classified PRs were all reviewed by review-lead. | user-answered | intent |
| D-2 | Which OpenSpec documents completeness reads | Each of `proposal.md`, `design.md`, `tasks.md` and `specs/**/*.md` that the change contains. Real consumer changes carry `design.md` and `tasks.md` only. Departs from the ticket's Kinds table: it read "the change's proposal, tasks and delta specs", and the body now names the four files the change contains. | user-answered | intent |
| D-3 | Ticket key on a non-lane PR | When the invocation names no ticket, review-lead takes the key from the PR. A body reference comes first, then the title, then the branch name. Inputs: the PR body, title and head branch (required), from `gh pr view`. Outputs: the key as code-review.mjs `issue`, the body reference's verb as `issueLink`, and the plain review's ticket: a `--ticket` file under github, `--jira-key` under jira. Errors: no open PR means the key comes from the current branch name (D-24). No key found means no scope seat and the D-8 entry. A ticket that cannot be read leaves the scope seat's existing `BLOCKED` path unchanged. | user-answered | intent |
| D-4 | A ticket AC against a `user-answered` or `ticket-sourced` record row | On a PR with a record, a human-answered row keeps governing a conflicting ticket item through the scope seat, unchanged (D-9). A plan or an OpenSpec document never excuses an AC: the ticket wins (D-6). A break of existing data, existing callers or a security boundary stays a finding whatever a row or document says. review-lead gets no new record prose for this. Departs from the ticket's Requirements item 2: it read "the ticket's acceptance criteria are the authority in every kind", and the body now names the record-row exception. | user-answered | intent |
| D-5 | What marks a PR as OpenSpec | The diff adds or modifies a file under `openspec/changes/<slug>/`. A path under `openspec/changes/archive/` does not count, so a PR that only archives is no-spec. A PR that touches two changes reads both. | user-answered | intent |
| D-6 | How review-lead checks an OpenSpec PR | Through its existing Plan/Spec Awareness rules, with the change's documents as the plan, after the ticket's ACs. Where a document and the ticket disagree, the ticket wins. An unchecked `tasks.md` box is not a finding on its own. OpenSpec's verify skill stays with #1463. | user-answered | intent |
| D-7 | Whether the blind plain review sees `openspec/` | It stays visible. `plain-review.sh` is untouched, and the blind tree keeps hiding only the plans dir, `.claude`, `.mcp.json` and `CLAUDE.local.md`. | user-answered | intent |
| D-8 | The report line on a PR with no ticket | Every PR with no ticket, with or without a record, gets `completeness: not checked, no ticket is referenced` on its `Not reviewed:` line. This reverses the shipped no-record silence at review-lead `SKILL.md:183` and `:696`. | user-answered | intent |
| D-9 | Whether #1464 changes the scope seat | No. The scope seat keeps its row grading and its rule that a row governs a conflicting ticket item. #1463 owns any change to the completeness seat. run: ``sed -n 60p plugins/review-toolkit/agents/scope-completeness-reviewer.md \| grep -o 'the row governs'`` → the row governs. From: F-2, F-13, F-25 | user-answered | intent |
| D-10 | A PR with both a record and an OpenSpec change | Both checks run. The scope seat grades the record, and review-lead reads the change as the plan, each after the ticket. Making second-shift's own intake emit OpenSpec, so the two forms converge, is future work outside this ticket. | user-answered | intent |
| D-11 | An AC block on the ticket | Added to #1464's body at intake, as AC-1 to AC-6, built from D-1 to D-8 and D-10. The Kinds table and the Requirements stay. | user-answered | intent |
| D-12 | Test form of AC-1 | Exempt. The detection rule is review-lead prose that no script runs, and the repo bans prose-presence tests. | user-answered | intent |
| D-13 | Test form of AC-2 | Exempt. It is review-lead prose that a model follows, and no deterministic test proves a model's reading. A scored bench run is barred before ship. | user-answered | intent |
| D-14 | Test form of AC-3 | Exempt. It is review-lead prose. | user-answered | intent |
| D-15 | Test form of AC-4 | Exempt. It is review-lead prose. A new `verdict-check.sh` rule would be an enforcement gate, which the review overhaul rules out. | user-answered | intent |
| D-16 | Test form of AC-5 | Exempt. It is review-lead prose. | user-answered | intent |
| D-17 | Test form of AC-6 | Holds. The lane's existing selftests, `run*-selftest.sh` and `plain-review-selftest.sh`, pass without the change and keep the lane's behavior. | user-answered | intent |
| D-18 | review-lead's record detection | Unchanged: a `<plansDir>/*-decisions.md` file that the diff adds. run: `grep -c 'diff-filter=A' plugins/review-toolkit/skills/review-lead/SKILL.md` → 1 | codebase-derived | fact |
| D-19 | Receivers of a Jira key | Both already take one, so no receiver changes. run: `grep -n 'requires args.issue' plugins/review-toolkit/workflows/code-review.mjs` → 156: GitHub issue number or JIRA ticket key. run: `grep -n 'jira-key' plugins/dev-pipeline/tools/plain-review.sh` → 21, 139 | codebase-derived | fact |
| D-20 | Existing OpenSpec support | None. The OpenSpec kind is new prose in review-lead. run: `git grep -il openspec -- plugins docs scripts \| wc -l` → 0 | codebase-derived | fact |
| D-21 | The existing no-ticket entry text | The D-8 entry reuses this text. run: `grep -c 'completeness: not checked, no ticket is referenced' plugins/review-toolkit/skills/review-lead/SKILL.md` → 1 | codebase-derived | fact |
| D-22 | Ticket-key patterns in a PR title and branch name | The repo's tracker rule: under github a number (`#N`, or the digits of a branch key), under jira `tracker.keyPattern`, else letters, a hyphen, digits. run: `sed -n 63,68p plugins/dev-pipeline/tools/branch-prefix.sh` → jira) `${2:-[A-Za-z]+-[0-9]+}`; *) `[0-9]+` | codebase-derived | fact |
| D-23 | A PR body naming two different tickets | A closing-keyword reference wins and grades the whole ticket. Otherwise the first reference counts, in partial mode. This extends review-lead's one-issue rule at `SKILL.md:359`. A body reference is `#N`, an issue URL, a Jira browse URL or `[KEY]`. | user-answered | intent |
| D-24 | The ticket key when no PR exists yet | review-lead takes it from `git branch --show-current`, with the D-22 patterns. An invocation that names a ticket still wins. | user-answered | intent |
| D-25 | An OpenSpec PR with no ticket | review-lead skips the plan read, so no completeness check of any kind runs. The D-8 entry is the report's only completeness line. | user-answered | intent |
| D-26 | Where a title or branch key may sit | A title key counts only as `#N` under github, and under jira as `[KEY]` or a conventional scope `type(KEY):`. A branch key counts only on a work branch `<tracker.branchPrefix><key>`, the formula `run.sh` names branches by, with the rest after the configured prefix as the whole key; with no `tracker.branchPrefix` in the config, no branch carries a key. Anything else is no key. Added in build: an unbounded parse turned `fix/v2-cleanup` into issue 2 and `UTF-8` into a Jira key, so a ticketless PR was graded against an unrelated ticket. Changed in build: a one-segment branch parse still read `chore/upgrade-node-20` as issue 20 and `fix/utf-8` as a Jira key, so only the configured work-branch namespace now carries a key. Changed in build: the first-word title place read `UTF-8: decode the BOM` as a Jira key, so a ticketless PR got a scope seat and a forced `ticket-unreadable` block, and the first word no longer counts. | user-delegated | intent |
| D-27 | The tracker when the config names none, and which body forms count | With no `tracker.type`, or no config, the tracker is github, as `code-review.mjs:378` and `branch-prefix.sh:64-66` default it. Under github a body reference is `#N` or an issue URL; under jira it is a Jira browse URL or `[KEY]`. A reference in the other tracker's form is not a key. Added in build: with no config, a body `#N` read as no key and dropped the scope seat that the old `#<number>` trigger spawned, and a body `[ABC-123]` reached the seat as a GitHub issue and blocked on an unreadable ticket. | user-delegated | intent |
| D-28 | Which repository a github body reference may name | A bare `#N` counts. An issue URL or `<owner>/<repo>#N` counts only when its owner and repo are the PR's own, read from the `url` field review-lead adds to its `gh pr view` call. A reference to another repository is no key. Added in build: `code-review.mjs` fetches the key with `gh issue view` in the current repository, so `Works around https://github.com/nodejs/node/issues/51234` graded or blocked on this repository's issue 51234; the unit is the `url` request field on the existing `gh pr view` read. | user-delegated | intent |

Options weighed:

- D-1: (a) review-lead only — no new mechanism: review-lead already tells record from no record (SKILL.md:168-184); the lane read sees no change; (b) also `/dev-pipeline:review` — it drops its refusal and posts verdicts and commit statuses on foreign PRs; (c) one shared prompt file — LOCKSTEP blocks across four files, a run.sh selftest, and a collision with #1463. The operator chose (a) because the classified PRs were all review-lead PRs.
- D-2: (a) whatever the change contains — covers design plus tasks and full OpenSpec, and departs from the ticket's list; (b) the ticket's list — only `tasks.md` exists on the real PRs, so `design.md` is never read; (c) `tasks.md` only — misses the design decisions. The operator chose (a) because the ticket's list reads almost nothing on real PRs.
- D-3: (a) body first, then title and branch — keeps the link verb for partial mode, with prose-only changes; (b) body references only — a PR keyed only in its title or branch gets no completeness check; (c) the caller names it — no new mechanism: today's behavior, with every review passing the key by hand. The operator chose (a) because the body carries the verb the scope gate needs.
- D-4: (a) the row stands as "decided" — unchanged from the lane's rule, with breaks still findings; (b) the AC wins — brings back the largest invalid-blocker class in the precision read. The operator chose (a) because flagging a decided departure was the main source of wrong blockers. Asked again after the probe found the seat's row rule: (a) rows govern through the seat, documents never excuse an AC — no new record prose; (b) the AC beats every row — contradicts D-9 and the seat's rule. The operator chose (a).
- D-5: (a) adds or modifies, archive excluded — catches a later tasks-only PR and leaves an archive-only PR out; (b) adds only — misses an implementation PR whose change landed earlier; (c) any `openspec/` path — an archive PR is checked against shipped work. The operator chose (a) because it catches the proposal-first flow.
- D-6: (a) reuse Plan/Spec Awareness — no new mechanism: review-lead reads the documents as the plan, and the scope seat is untouched; (b) the scope seat reads them — a second file and the seat #1463 measures; (c) adopt OpenSpec verify — #1463's measured arm, which goes around the end-only testing plan. The operator chose (a) because it adds no mechanism and leaves verify to #1463.
- D-7: (a) leave visible — no new mechanism: `plain-review.sh` untouched, and no excusing seen in the 3 OpenSpec PRs; (b) hide them — a `blind_paths` change in a lane tool, with a selftest case. The operator chose (a) because hiding needs new exclusion with no evidence of harm.
- D-8: (a) reuse the `Not reviewed:` entry — no new mechanism: existing text in the section readers scan; (b) a Summary sentence — a second place a gap is reported. The operator chose (a) because the text and the section already exist.
- D-9: (a) out of scope — the seat stays, and #1463 owns it; (b) bring row-grading removal to review-lead — a second agent file and the Step 4 gate, colliding with #1463. The operator chose (a) because #1464 routes documents to the checks that exist.
- D-10: (a) check both — no new mechanism: two independent checks with no precedence rule; (b) the record wins — a precedence sentence, and a contradicting `design.md` goes unseen. The operator chose (a), and added that second-shift should soon emit OpenSpec itself so the forms converge.
- D-11: (a) add an AC-n block — a tracker write, and Test intent holds the ids; (b) departure lines only — `ACs: none`, and reviewers infer what to score. The operator chose (a) because stable ids give both lane reviewers the same thing to score.
- D-12: (a) exempt — no test file, and the review scores it; (b) a script with a selftest — a new unit and a second copy of the rule. The operator chose (a).
- D-13: (a) exempt — the review scores it; (b) a bench case — a scored, model-billed run, barred before ship. The operator chose (a).
- D-14: (a) exempt — recorded as its own row; (b) a `verdict-check.sh` rule — an enforcement rule the overhaul excludes. The operator chose (a).
- D-15: (a) exempt — recorded as its own row; (b) a `verdict-check.sh` rule with a selftest — an enforcement rule the overhaul excludes. The operator chose (a).
- D-16: (a) exempt, with AC-6 holds — prose with no runner; (b) both exempt — nothing runs the lane suites for AC-6 in particular. The operator chose (a).
- D-23: (a) a closing reference wins, else the first — extends `SKILL.md:359`, with four link forms; (b) ambiguous means no key — an epic-plus-slice body gets no completeness check; (c) the first reference — a leading epic reference grades the epic in partial mode. The operator chose (a).
- D-24: (a) the branch name — a pre-PR review keeps a completeness check; (b) no key — today's pre-PR behavior unless the invocation names a ticket. The operator chose (a) because the branch is D-3's own last step.
- D-25: (a) skip the plan read — no check without a ticket, as records today, and the D-8 line stays true; (b) read it anyway — blockers beside a line saying completeness was not checked. The operator chose (a) because a plan is checked against the ticket.
- D-17: (a) holds — the lane's selftests run at the head; (b) exempt — the review alone checks that no lane file changed. The operator chose (a).
- D-26: (a) bounded title places (`#N`; `[KEY]` or `type(KEY):`, never the first word), and a branch key only as `<tracker.branchPrefix><key>` with the configured prefix — no new mechanism: the existing `tracker.branchPrefix` that review-lead already receives in its `tracker` group (`SKILL.md:22`); a ticketless PR stays ticketless, and a repo with no configured prefix gets no branch key; (b) the one-segment branch shape `branch-prefix.sh:41-61` parses — `chore/upgrade-node-20` grades issue 20 and `fix/utf-8` blocks on an unreadable ticket; (c) resolve an unset prefix through `branch-prefix.sh`'s remote-branch vote — a dependency of review-toolkit on a dev-pipeline tool for one fallback; (d) any key-shaped token in the title or branch — `fix/v2-cleanup` grades issue 2 and `UTF-8` blocks on an unreadable ticket; (e) drop title and branch as sources — departs from D-3 and loses a key-only-in-title PR; (f) (a) plus the title's first word when it is the whole key — `UTF-8: decode the BOM` blocks on an unreadable ticket, while an `ABC-123: …` title still has its body or branch key; the build chose (a) because the configured prefix names the repo's work branches and needs no new reader.
- D-27: (a) a missing tracker is github, and each tracker counts only its own body forms — matches the tracker `code-review.mjs:378` fetches from, so a no-config `Closes #758` keeps its scope seat and a no-config `[ABC-123]` is no key; (b) a missing tracker reads letters, a hyphen and digits — a no-config `#758` loses its scope seat, and `[ABC-123]` is fetched with `gh issue view` and blocks; (c) all four body forms under every tracker — a Jira key in a github repo reaches the seat as a GitHub issue and blocks; the build chose (a) because the key must match the tracker the seat fetches from.
- D-28: (a) a URL or `<owner>/<repo>#N` counts only when it names the PR's own repository, read from the `url` field added to the existing `gh pr view` call — a cross-repo workaround link stays no key, and a same-repo URL keeps its scope seat; (b) No new mechanism: keep every issue URL as D-27 wrote it (`plugins/review-toolkit/skills/review-lead/SKILL.md:219`) — `nodejs/node/issues/51234` reaches the seat as this repository's issue 51234 and grades an unrelated ticket or blocks; (c) drop issue URLs as a body form — no new field, but departs from D-23's four link forms and loses a PR keyed only by a same-repo URL; the build chose (a) because the seat fetches in the PR's own repository, and the PR's `url` is the one place that names it.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: exempt — review-lead prose that no script runs, and the repo bans prose-presence tests
AC-2: exempt — review-lead prose that a model follows; no deterministic test proves it, and a scored run is barred before ship
AC-3: exempt — review-lead prose
AC-4: exempt — review-lead prose; a verdict-check.sh rule would be an enforcement gate the overhaul excludes
AC-5: exempt — review-lead prose
AC-6: holds — the lane's run*-selftest.sh and plain-review-selftest.sh suites pass unchanged at the head

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `Not reviewed:` line on a PR with no ticket | decided (D-8) |
| S-2 | Completeness findings on an OpenSpec PR | decided (D-6) |
| S-3 | The ticket key handed to the scope seat and plain review | contract (D-3) |
| S-4 | A PR with both a record and an OpenSpec change | decided (D-10) |
| S-5 | A PR that only archives an OpenSpec change | decided (D-5) |
| S-6 | The blind plain review's tree and diff | decided (D-7) |
| S-7 | A ticket AC against a decided record row | decided (D-4) |
| S-8 | `/dev-pipeline:review` and `run.sh` on a non-lane PR | out-of-scope — the lane is unchanged, per D-1. |
| S-9 | The scope seat's row grading and verdict | out-of-scope — #1463 owns the completeness seat, per D-9. |
| S-11 | A review-lead run before a PR exists | decided (D-24) |
| S-12 | An OpenSpec PR with no ticket | decided (D-25) |
| S-13 | A PR body naming two tickets | decided (D-23) |
| S-10 | `plain-review.sh run` flags and exit codes | out-of-scope — used as it is, and D-1 keeps the lane tool unchanged. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written, with an AC block added on the operator's yes. spec-reviewer: not implementable as written, with two blockers: which session, and OpenSpec detection. Both became interview questions. The probe ran on the AC block added at the Receipt. It reported every AC covered and five guess-points. The code settled one (D-22), and the operator answered four (D-4 again, D-23 to D-25).

Split: not split. One deliverable, the kind handling in review-lead's prose, fits one PR.

Explore: done. Read review-lead's SKILL.md, the scope seat, plain-review.sh and both blind prompts, `/dev-pipeline:review`, a consumer repo's OpenSpec history and the consumer's OpenSpec plugin.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: review-surface-inventory opus 6 · kind-detection-fixtures opus 6 · authority-precedence opus 6 · ticket-key-plumbing opus 6 · premortem opus 6
Tally: rows added 1 · snapshot claims overturned 0 · questions added 1 (D-9)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | review-surface-inventory | Three surfaces each find the record differently (`run.sh:295`, `review/SKILL.md:29-35`, `review-lead/SKILL.md:170-179`). | already-had | already had — D-1 |
| F-2 | review-surface-inventory | The scope seat lets a row win over a conflicting ticket item (`scope-completeness-reviewer.md:60`). | new | became D-9 |
| F-3 | review-surface-inventory | review-lead runs only the plain review, and its completeness comes from the scope seat (`review-lead/SKILL.md:413-416`). | already-had | already had — D-1 |
| F-4 | review-surface-inventory | OpenSpec documents reach the blind tree and diff (`plain-review.sh:61`, probe). | already-had | already had — D-7 |
| F-5 | review-surface-inventory | On the Jira path only prose keeps a record link from the blind session (`plain-review.sh:83`). | not material | not material — lane tool, unchanged by D-1 |
| F-6 | review-surface-inventory | The eval arms present the no-record case differently (`replay.py:36`). | not material | not material — measurement is outside this ticket |
| F-7 | kind-detection-fixtures | review-lead's record rule groups OpenSpec with no-spec (`review-lead/SKILL.md:170-179`, probe). | already-had | already had — D-5 |
| F-8 | kind-detection-fixtures | `run.sh` finds a record only by its lane name (`run.sh:295-296`). | not material | not material — the lane is unchanged, per D-1 |
| F-9 | kind-detection-fixtures | An archive PR shows OpenSpec files as renames (upstream OpenSpec docs, probe). | already-had | already had — D-5 |
| F-10 | kind-detection-fixtures | No OpenSpec rule exists today (`git grep -il openspec`). | already-had | already had — D-20 |
| F-11 | kind-detection-fixtures | Blind sessions see OpenSpec files but not the record (`plain-review.sh:61-72`, probe). | already-had | already had — D-7 |
| F-12 | kind-detection-fixtures | review-lead looks for no key in the PR and stays silent with no ticket (`review-lead/SKILL.md:183,396-409`). | already-had | already had — D-3, D-8 |
| F-13 | authority-precedence | The lane keeps a finding against a row, while the scope seat lets the row govern (`review/SKILL.md:110`, `scope-completeness-reviewer.md:60`). | new | became D-9 |
| F-14 | authority-precedence | Lane pass 2 ranks the ticket and a row equally (`review/SKILL.md:110,137-139`). | not material | not material — lane internals, unchanged by D-1 |
| F-15 | authority-precedence | Plan/Spec Awareness weights a plan equal to the ticket (`review-lead/SKILL.md:157,166`). | already-had | already had — D-6 |
| F-16 | authority-precedence | No prompt ranks OpenSpec documents against the ticket (`review-lead/SKILL.md:155`). | already-had | already had — D-6 |
| F-17 | authority-precedence | The ticket has no AC heading, so "acceptance criteria" has no referent (`scope-completeness-reviewer.md:67`). | already-had | already had — D-11 |
| F-18 | authority-precedence | No path reports that completeness went unchecked with no ticket (`review-lead/SKILL.md:696`). | already-had | already had — D-8 |
| F-19 | ticket-key-plumbing | review-lead recognizes only `#N`, and only the lane parses a Jira key (`review-lead/SKILL.md:99,248`). | already-had | already had — D-3 |
| F-20 | ticket-key-plumbing | A Jira key is fetched as a GitHub issue without the tracker group (`code-review.mjs:378`). | not material | not material — review-lead already passes the tracker group (SKILL.md:22) |
| F-21 | ticket-key-plumbing | `plain-review.sh ticket-text jira` with no key crashes (probe). | not material | not material — lane tool, pre-existing, unchanged by D-1 |
| F-22 | ticket-key-plumbing | The join drops the blind review's ticket-unavailable note (`verdict-join.sh:11`). | not material | not material — pre-existing join behavior outside this ticket |
| F-23 | ticket-key-plumbing | A no-record PR with no ticket says nothing about completeness (`review-lead/SKILL.md:696`). | already-had | already had — D-8 |
| F-24 | ticket-key-plumbing | No selftest pins the missing-key and missing-file plain-review paths (`plain-review-selftest.sh`). | not material | not material — plain-review.sh is untouched |
| F-25 | premortem | A row that narrows an AC passes review-lead's gate (`scope-completeness-reviewer.md:60`). | new | became D-9 |
| F-26 | premortem | A ticketless, recordless PR approves without a completeness word (`review-lead/SKILL.md:183-184`). | already-had | already had — D-8 |
| F-27 | premortem | review-lead pulls no ticket key from the PR body (`review-lead/SKILL.md:407`). | already-had | already had — D-3 |
| F-28 | premortem | OpenSpec documents are visible to the blind arms (`plain-review.sh:61-66`, probe). | already-had | already had — D-7, D-5 |
| F-29 | premortem | `/dev-pipeline:review` and review-lead can give one PR two kinds (`review/SKILL.md:29-35`). | not material | not material — the lane is unchanged, per D-1 |
| F-30 | premortem | The end replay cannot see a wrong kind (`review-replay-eval/README.md:33`). | not material | not material — a fact about the end read, told to the operator |

### Snapshot

    # #1464 snapshot — written before the fan-out pool was read

    ## Register

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q-1 | Which session gains the four-kind handling | open — review-lead reviews non-lane PRs today; /dev-pipeline:review refuses them (review/SKILL.md:32-35); recommend review-lead only, lane unchanged |
    | Q-2 | What marks a PR as OpenSpec | open — recommend: the diff adds or modifies a file under openspec/changes/<slug>/, archive/ excluded |
    | Q-3 | Which OpenSpec documents completeness reads | open — the ticket names proposal, tasks, delta specs; real consumer changes carry only design.md and tasks.md |
    | Q-4 | What an OpenSpec gap becomes | open — recommend reuse of review-lead's Plan/Spec Awareness rules (missing requirement = completeness blocker, scope creep = note) |
    | Q-5 | Do the blind passes see openspec/ | open — the blind tree drops only the plans dir (plain-review.sh:10, blind_paths); recommend leave visible |
    | Q-6 | No-ticket, no-record report line | open — ticket reverses #1450 AC-2 and review-lead/SKILL.md:183,696; recommend the existing Not reviewed entry |
    | Q-7 | Ticket key on non-lane PRs: source and receivers | open — review-lead recognizes only #N (SKILL.md:99,248); consumer PRs name Jira keys in title, branch and body links; receivers code-review.mjs issue arg and plain-review --jira-key |
    | Q-8 | Req 2 (ticket ACs the authority) vs #1459's "decided: <where>" for a user-answered departure | open |
    | Q-9 | A PR with both a record and an OpenSpec change | open |
    | Q-10 | Measurement | out — #1458 req 3: ships on code review and selftests; no replay gate |

    ## Facts

    - Lane PR: the PR body names a decisions.md token; /dev-pipeline:review refuses a PR without one (review/SKILL.md:32-35).
    - review-lead's record: a `<plansDir>/*-decisions.md` the diff adds (review-lead/SKILL.md:170-179); "no record, no paperwork" (:181-184).
    - review-lead no-record + ticket: missing requirement = `[blocker] [Completeness]` with no paperwork fix (:692).
    - review-lead no ticket: "the report says nothing about it" on a no-record PR (:696); #1450 AC-2 shipped it.
    - Blind prompts drop their ticket-only lines with no ticket (plain-review.sh:93-98).
    - code-review.mjs takes `issue` as "GitHub issue number or JIRA ticket key" (:156).
    - OpenSpec appears nowhere in plugins/ or docs/.
    - Consumer OpenSpec changes: `openspec/changes/<slug>/{design.md,tasks.md,.openspec.yaml}`, archived under `openspec/changes/archive/<date>-<slug>/` (a consumer repo's git log; the consumer's OpenSpec plugin, archive command).
    - #1463 req 1 owns OpenSpec's verify skill as a measured arm.
    - spec-reviewer: B1 (which session), B2 (OpenSpec detection/output); gaps: no AC block, unchanged rows unmarked, #1450 AC-2 reversal, req 3 target, precedence, #1463 overlap.

</details>
