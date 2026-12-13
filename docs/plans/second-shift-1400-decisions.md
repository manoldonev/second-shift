# Decision record — #1400 The build is granted the whole bot wrapper that the review is denied

Receipt: v5

## Summary

With the bot on, the lane build's allowlist grants only the review reply through the wrapper, `$GH pr comment * --body-file *`, in place of `Bash($GH *)`. The shared deny list gains rules that refuse `gh pr comment` and `$GH pr comment` with `--edit-last` or `--delete-last`, on every run. A script or a lead word can still reach the wrapper, because deny rules match typed text only.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which wrapper commands the build is granted | `Bash($GH pr comment * --body-file *)` only, in place of `Bash($GH *)` in `build_allowlist` when the bot is on. It is the one wrapper call a build prompt names. | user-answered | intent |
| D-2 | `--edit-last` and `--delete-last` under the narrowed grant | Denied by `Bash(<cmd> pr comment *--edit-last*)` and `Bash(<cmd> pr comment *--delete-last*)`. The verdict is the bot's last comment, and the allow rule alone matches these flags. | user-answered | intent |
| D-3 | The deny rules when the bot is off | The rules apply on every run, bot on or off. | user-answered | intent |
| D-4 | Where the deny rules go | Appended to the shared `$DISALLOWED`, after `$GH` is resolved. Every lane session gets them. Only the build holds a `pr comment` grant, so only the build changes. | user-answered | intent |
| D-5 | How the selftest checks the grants | Extend the bot case `(v1)` in `run-claim-selftest.sh` with literal `granted` checks for AC-1 and AC-2. Check AC-3 on the build's `--disallowedTools` value, not with `granted()`, in `(v1)` and one bot-off case. | user-answered | intent |
| D-6 | Which command forms the deny rules name | Literal `gh` always, and `$GH` too when it is not `gh`. This covers the build's `Bash(gh pr comment*)` grant with the bot on, and a `GH` variable in the operator's shell. run: `sed -n 1362p plugins/dev-pipeline/skills/run/run.sh` → `Bash(gh pr comment*)` in the base allowlist. From: F-5, F-10, F-16, F-21, F-28 | user-answered | intent |
| D-7 | How the ticket states the guarantee | As permission rules: the Goal names the grant and the deny rules, AC-3 checks the deny value only. A script under `Bash(bash $WT/*)` or a lead word such as `env` stays out of scope. run: `grep -n "isn't a security boundary" permissions.md` → 271. From: F-5, F-22, F-23, F-29 | user-answered | intent |
| D-8 | AC-1's test form | `holds`. Today's `Bash($GH *)` already grants the reply, so its test passes without the change, and it guards that the narrowing keeps the reply. | user-answered | intent |
| D-9 | The wrapper calls a build prompt names | Only the later-round reply, `$GH pr comment <pr> --body-file <file>`. `$GH pr view` appears only in `review_allowlist`. run: `grep -o '\$GH [a-z]* [a-z]*' plugins/dev-pipeline/skills/run/run.sh \| sort \| uniq -c` → 1 `$GH pr comment`, 1 `$GH pr view`, 1 `$GH but not` | codebase-derived | fact |
| D-10 | `$GH` is resolved before `$DISALLOWED` is set | Yes. The bot path is set at line 263 and `$DISALLOWED` at line 431. run: `grep -n '^DISALLOWED=\|then GH=' plugins/dev-pipeline/skills/run/run.sh` → 263, 431 | codebase-derived | fact |
| D-11 | How Claude Code applies the rules | A deny rule wins over a matching allow rule. `*--edit-last*` matches the flag before or after `--body-file`, and the plain reply runs. run: `claude -p --model haiku --allowedTools 'Bash(/nonexistent/gh pr comment * --body-file *)' --disallowedTools 'Bash(/nonexistent/gh pr comment *--edit-last*)'` → on 2.1.333, one command each: flag last denied, flag first denied, plain reply ran (exit 127). From: F-1, F-6 | codebase-derived | fact |
| D-12 | Current users of `--edit-last` or `--delete-last` | None in the repo, so the new deny rules block nothing in use. run: `grep -rnE -- '--(edit\|delete)-last' plugins scripts tools docs \| wc -l` → 0. From: F-18, F-30 | codebase-derived | fact |

Options weighed:

- D-1: (a) reply only, `Bash($GH pr comment * --body-file *)` — a build that tries another wrapper call is denied, and the denial shows in the review's scheduler input; (b) reply plus `$GH pr view*` — adds a grant with no caller; (c) prefix `$GH pr comment*` — a build can delete or rewrite its last bot comment. The operator chose (a) because it is the exact set the prompts use.
- D-2: (a) deny the two flags with build-wide deny rules — closes the class that the review grant's comment names, at the cost of more deny entries; (b) accept the gap — no new mechanism, but a build can still rewrite or delete the bound verdict. The operator chose (a) because it closes the class `run.sh:1376` names.
- D-3: (a) every run, keyed on the command the verdict goes through — same rules, also covers bot-off runs, where plain `gh` posts the verdict; (b) bot on only — the bot-off hole stays. The operator chose (a) because with the bot off the build can rewrite the operator's verdict today.
- D-4: (a) shared `$DISALLOWED` — one list, every session gets the rules, and only the build holds a `pr comment` grant; (b) a build-only deny string — SPAWN_COMMON is split and every spawn site is touched. The operator chose (a) because it adds no mechanism and breaks no containment-based selftest.
- D-5: (a) extend `(v1)` with literal calls — cheap and fails on today's grant, while mv5's exact-line check pins the prompt shape; (b) assert in mv5 — covers drift in one place, but `granted()` must move into the selftest lib or be copied. The operator chose (a) twice, the second time after the late finding F-11, because (v1) and mv5 together pin both ends.
- D-6: (a) deny both forms — two more entries, closes the bot-on operator path and the `GH`-variable path, and makes the bot-off test meaningful; (b) keep `$GH` only — the build can still edit the operator's last comment with the bot on. The operator chose (a) because the selftests set `$GH` to a fake path, so only a literal rule proves plain `gh` is covered.
- D-7: (a) state it as rules, with an Out bullet for script and lead-word routes — a body edit only; (b) the same, plus a follow-up issue — no known fix fits, so the issue likely stays open. The operator chose (a) because the docs say deny rules are not a security boundary and the build needs `bash $WT/*`.
- D-8: (a) `holds` — the scheduler keeps AC-1's test off the fails-without check and the head still runs it; (b) behavior AC — the fails-without check refuses the build's plan. The operator chose (a) because AC-1 guards that the narrowing keeps the reply.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: holds — with the bot on, the build's `--allowedTools` still grants `<wrapper> pr comment 12 --body-file f.md`
AC-2: with the bot on, the build's `--allowedTools` grants none of `<wrapper> api -X DELETE x`, `<wrapper> pr merge 12` and `<wrapper> issue edit 3 --add-label x`
AC-3: the build's `--disallowedTools` value holds the literal `gh` edit-last and delete-last rules in a bot-off run, and those plus the wrapper's in `(v1)`

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The build session's `--allowedTools` value | decided (D-1) |
| S-2 | Every lane session's `--disallowedTools` value | decided (D-6) |
| S-3 | The review, pass-1 and plain sessions | decided (D-4) |
| S-4 | The later-round reply line in the build prompt | out-of-scope — it already names the granted shape, and this ticket leaves it unchanged. |
| S-5 | The permission hook's text for an ungranted wrapper call | out-of-scope — it fires only on a shape the prompt does not name. |
| S-6 | The interactive `/dev-pipeline:build` session | out-of-scope — it runs under the operator's own permissions, not this allowlist. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: interviewed (feature mode) on a thin ticket. The body was replaced on the operator's yes, then amended once after the fan-out. spec-reviewer: one blocker, closed by D-2. The re-check found it ready for implementation. implementability-probe: no guess-points, AC-1 to AC-3 covered, no changed meaning.

Split: not triggered. No epic label, and the ticket has one deliverable.

Explore: done. Read `build_allowlist`, `review_allowlist`, the later-round reply prompt, the `$GH` resolution, the shared deny list, and the run-claim and run-verdict selftests. Probed the CLI deny matcher live.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: rule-matching-semantics opus 6 · caller-parity opus 6 · shared-deny-list-blast-radius opus 6 · verdict-integrity-routes opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 0 · questions added 2 (D-6, D-7)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | rule-matching-semantics | Per the docs, deny wins over allow, and a mid-rule `*` lets the allow rule match `--edit-last` (`permissions.md:56,167`). | new | became D-11 |
| F-2 | rule-matching-semantics | The selftest's `granted()` agrees with the docs on every single-command AC case (`run-claim-selftest.sh:85`). | not material | not material — confirms the test helper; changes no row |
| F-3 | rule-matching-semantics | `granted()` differs from the docs on compound commands, wrappers and the `:*` suffix (`run-claim-selftest.sh:85`). | not material | not material — no AC test uses those forms |
| F-4 | rule-matching-semantics | `granted()` has no deny model, so AC-3 must read the `--disallowedTools` value (`run-claim-selftest.sh:85`). | already-had | already had — D-5 |
| F-5 | rule-matching-semantics | The deny rules cover only the resolved `$GH` form, and deny rules are not a security boundary (`permissions.md:271`). | new | became D-6, D-7 |
| F-6 | rule-matching-semantics | The docs never show a trailing unspaced `*` matching empty text, so a flag-last match is unverified (`permissions.md:205`). | new | became D-11 |
| F-7 | caller-parity | The build prompt names one wrapper call, the later-round reply (`run.sh:1159`). | already-had | already had — D-9 |
| F-8 | caller-parity | `gh issue edit` appears only in the no-scratch branch and is ungranted before and after (`run.sh:1176`). | not material | not material — the ticket does not change it |
| F-9 | caller-parity | No selftest assertion depends on `Bash($GH *)` (`run-claim-selftest.sh:97`). | not material | not material — nothing to update |
| F-10 | caller-parity | With the bot on, plain `gh pr comment --edit-last` stays granted to the build (`run.sh:1362`). | new | became D-6 |
| F-11 | caller-parity | The bot case `(v1)` runs one round; mv5 is the bot-on later-round fixture (`run-verdict-selftest.sh:81`). | already-had | already had — D-5 |
| F-12 | caller-parity | `-F` is the short form of `--body-file`; the two flags have no short form (`gh pr comment --help`). | already-had | already had — D-2 |
| F-13 | shared-deny-list-blast-radius | `$GH` takes four values at line 431, by bot status and `RUN_GH` (`run.sh:99,263`). | not material | not material — no case changes a row |
| F-14 | shared-deny-list-blast-radius | Only the build changes; the blind sessions already deny all of Bash (`plain-review.sh:53`). | already-had | already had — D-4 |
| F-15 | shared-deny-list-blast-radius | A `)` in the wrapper path splits the rule in the CLI's parser (CLI 2.1.333 `Jf`). | not material | not material — the build allowlist has the same exposure today |
| F-16 | shared-deny-list-blast-radius | A `$GH`-only deny leaves literal `gh` open with the bot on or a `GH` variable set (`run.sh:99,1362`). | new | became D-6 |
| F-17 | shared-deny-list-blast-radius | `granted()` splits on every comma, unlike the CLI (`run-claim-selftest.sh:87`). | not material | not material — selftest paths hold no comma |
| F-18 | shared-deny-list-blast-radius | Nothing in the lane calls `--edit-last` or `--delete-last` (`run.sh:1707`). | new | became D-12 |
| F-19 | verdict-integrity-routes | `gh api graphql` can change comments with no `-X` (`minimize-verdicts.sh:53`). | already-had | already had — D-1 |
| F-20 | verdict-integrity-routes | With the bot on, the build's `--edit-last` targets the bot's verdict (`run.sh:1707`). | already-had | already had — D-2 |
| F-21 | verdict-integrity-routes | With the bot off, only the new deny closes `gh pr comment --edit-last` (`run.sh:1362`). | new | became D-6 |
| F-22 | verdict-integrity-routes | A script under `Bash(bash $WT/*)` reaches the wrapper past any deny rule (`run.sh:1361`). | new | became D-7 |
| F-23 | verdict-integrity-routes | `cmd_grants` grants `Bash(env*)` and `Bash(find*)` from the configured checks (`run.sh:411`). | new | became D-7 |
| F-24 | verdict-integrity-routes | The settings files and the permission hook add no route to the wrapper (`lane-permission-hook.sh:10`). | not material | not material — confirms no other route |
| F-25 | premortem | The one bot-on build on this machine used only the granted reply shape (transcripts of run 1383). | already-had | already had — D-1 |
| F-26 | premortem | `-F`, `--body-file=` and a flag before the PR number are not granted after the change (`run-claim-selftest.sh:85`). | not material | not material — the prompt names the granted shape |
| F-27 | premortem | The permission hook tells a build to skip an ungranted wrapper call (`lane-permission-hook.sh:64`). | not material | not material — fires only on a shape the prompt does not name |
| F-28 | premortem | With the bot on, `gh pr comment --edit-last` edits the operator's last comment (`run.sh:1362`). | new | became D-6 |
| F-29 | premortem | CI cannot test the real matcher, so "wherever it stands" can go green falsely (`run-claim-selftest.sh:85`). | new | became D-7 |
| F-30 | premortem | The shared deny blocks nothing a lane session or a doc uses today (`plain-review.sh:47`). | new | became D-12 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Which wrapper commands the build is granted | `Bash($GH pr comment * --body-file *)` only, in place of `Bash($GH *)` (operator) |
    | D-2 | `--edit-last` / `--delete-last` under the narrowed grant | Denied by two rules `Bash($GH pr comment *--edit-last*)`, `Bash($GH pr comment *--delete-last*)` (operator) |
    | D-3 | Bot off | The same two rules on every run, keyed on `$GH`, which is plain `gh` then (operator) |
    | D-4 | Where the deny rules go | Appended to the shared `$DISALLOWED` (run.sh:431); every lane session gets them (operator) |
    | D-5 | Test shape | Extend `(v1)` in run-claim-selftest.sh with literal `granted` checks; AC-3 checked on the build's `--disallowedTools` value in `(v1)` and one bot-off case (operator) |
    | D-6 | The only wrapper call a prompt names | `$GH pr comment <pr> --body-file <file>`, the later-round reply (run.sh:1159); `$GH pr view` appears only in review_allowlist |
    | D-7 | `$GH` is resolved before `$DISALLOWED` is set | GH set at run.sh:263, DISALLOWED at run.sh:431 |
    | D-8 | Verdict identity | The scheduler posts the joined verdict with `"$GH" pr comment "$PR" --body-file` (run.sh:1707) |
    | D-9 | Deny wins over allow | The repo already relies on it: pass 1 gets allow `Read,Grep,Glob` and deny `Read(/<main>/**)` (run-pass1-selftest.sh:30-31) |
    | D-10 | build_allowlist is round-independent | `build_allowlist()` takes no argument (run.sh:1359) |

    Facts held: spec-reviewer round 1 found one blocker (glob grants `--edit-last`), closed by D-2; round 2 ready for implementation. Knowledge source: none declared. Out: review_allowlist, bot-commit.sh grants, `bash $GH` form, interactive build, bot identity removal.

</details>
