# Decision record — #1315 The plan gate's mtime fallback cannot find a plan in a real session

Receipt: v6

## Summary

The plan gate has a third tier that looks for a plan file in the plans directory. Where `find` has no `-newermB`, that tier uses the transcript's modification time and can never match in a real session. This ticket drops that branch. The gate then warns that the tier is unavailable, and it still allows. The header and the selftest say so.

Open regions: none.

Provenance legend: `user-answered` = the operator answered a question. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What the third tier does where `find` has no `-newermB` | The `-newer` branch goes. The hook lints no file, warns that the tier is unavailable, and allows with exit 0. The tier stays unchanged where `find` has `-newermB`. | user-delegated | intent |
| D-2 | Why the branch cannot work | A plan written before the last transcript append matches `-newermB` and does not match `-newer`. Tried on macOS, with `$d/t` appended after `$d/p.md`. run: `find $d -name '*.md' -newermB $d/t; find $d -name '*.md' -newer $d/t` → the first prints p.md, the second prints nothing | codebase-derived | fact |
| D-3 | Which `find` has `-newermB` | The macOS `find` has it. The GNU `find` on the Linux CI runner does not. run: `gh run view 50990189594 --log \| grep 'newermB supported'` → ubuntu 0, macos 1. Busybox has only `-newer`. run: `grep -c newerXY find.c` on the busybox source → 0. The hook probes, and never reads the OS name. | codebase-derived | fact |
| D-4 | What `-newermB` compares | The plan's modification time with the transcript's birth time. It is not the plan's birth time. run: `man find \| col -b \| grep -A5 'newerXY file'` → X=m is modification time, Y=B is inode creation time | codebase-derived | fact |
| D-5 | Can a call reach the third tier today | Not with a normal input: the hooks reference lists `plan` and `planFilePath`. run: `curl -sL https://code.claude.com/docs/en/hooks.md \| grep -cE '^\\| .(plan\|planFilePath). '` → 2. Claude Code 2.1.285 fixed a missing plan in hooks, so an older version may reach it. Whether that call also lacked `planFilePath` is not verified. run: `curl -sL https://raw.githubusercontent.com/anthropics/claude-code/main/CHANGELOG.md \| grep -c 'missing or outdated plan on ExitPlanMode'` → 1 | codebase-derived | fact |
| D-6 | A `find` that fails for another reason | It still blocks with exit 2 and the text `candidate scan failed`. When the `-newermB` probe fails, the hook runs the same scan of the plans directory without `-newermB`. If that scan fails, the hook blocks. If it works, the hook gives the warning of D-1. | user-delegated | intent |
| D-7 | The warning text | One line through `allow_warn`. It says that this `find` has no `-newermB`, so the plan cannot be tied to this session. It contains the literal `-newermB`. It differs from the text for no fresh plan. | user-delegated | intent |
| D-8 | The other outcomes of the gate | Unchanged. No plans directory, no transcript, no fresh plan and several fresh plans each warn and allow. One fresh plan is linted. | user-delegated | intent |
| D-9 | The header text | Item 3 of the resolution order says four things. The tier takes plan files modified after the transcript was created. It needs `find -newermB`, which macOS has and GNU `find` on Linux does not. Without it, the tier is unavailable and the gate warns and allows. A broken scan blocks. The words about an mtime fallback and a working tier go. | user-delegated | intent |
| D-10 | Case t3h | It uses the `find` stand-in that rejects `-newermB`. It writes the plan, waits one second and appends to the transcript. It expects exit 0 and the warning of D-7. It asserts the warning text, because today's hook also exits 0 there. | user-delegated | intent |
| D-11 | The cases that use the real `find` | t3c, t3d, t3e, t3f and t3p keep today's assertions where the suite's `NEWERMB` is 1. Where it is 0, each expects exit 0 and the warning of D-7. A macOS run cannot show a mistake there. The Ubuntu CI shards show it: they run the suite with the real GNU `find`. Changed in build: the build session could not make a stand-in executable, because `chmod` is not on its allowlist, so CI replaces the local run with the stand-in first on `PATH`. | user-delegated | intent |
| D-12 | The suite's own prose | The comments and the info line that claim the same behavior on both platforms change to match. So does the comment above t3i, where it describes a retry with `-newer`. The t3h title and comment drop the issue number. No other case or comment changes. | user-delegated | intent |
| D-13 | Proof for AC-1 and AC-3 | AC-1 is exempt from a test. The review reads the header against the hook. AC-3 is `holds`, because t3i and t3j pass today and must still pass. The operator approved the exemptions when the calling session asked for this batch: "Approve these, I spot-check text". | user-answered | intent |

Options weighed:

- D-1: (a) No new mechanism: drop the branch and warn — the result of a real session stays the same, and the message becomes true; a bad plan on Linux still passes when both input fields are absent; (b) compare with a timestamp from the transcript through `-newermt` — makes the tier work on Linux, and adds a parser of the transcript format for a path that a current version does not reach; (c) delete the tier — least code, but an older Claude Code on macOS that sends neither field loses the block of a bad plan. The agent chose (a) because the ticket recommends it and today's code does not make it wrong. Older versions make (c) more than a matter of taste.
- D-6: (a) a second plain scan after the failed probe — one more `find` call, and a broken scan still blocks; (b) allow on every failed probe — a broken `find` passes every plan, against the rule in the header; (c) match the error text of `find` — breaks with the version and the locale. The agent chose (a) because it keeps today's block and case t3i.
- D-7: (a) name the missing `-newermB` — the reader sees the cause; (b) reuse the text for no fresh plan — it says that a scan found nothing, when no scan ran. The agent chose (a) because the ticket asks for an honest warning.
- D-8: (a) keep warn-and-allow — no session is blocked for something its user cannot fix; (b) block when no plan can be found — stricter, and it stops every such session on Linux. The agent chose (a) because nothing in the ticket gives a reason to change it.
- D-9: (a) state each `find` in the header — matches the hook; (b) only delete the wrong sentence — leaves a reader to find the Linux result in the code. The agent chose (a) because AC-1 asks for it.
- D-10: (a) assert the warning text — fails on today's hook; (b) assert only the exit code — passes on today's hook and proves nothing. The agent chose (a) because the case must fail without the change.
- D-11: (a) two expected results by the existing probe — both CI platforms stay live; (b) skip the cases on Linux — loses the check that the gate allows there; (c) a stand-in that emulates birth time on Linux — tests the stand-in. The agent chose (a) because the suite already computes the probe. For the run without `-newermB`: (d) the stand-in first on `PATH` in the build — needs an executable stand-in, which the build session may not create; (e) the Ubuntu CI shards — the real GNU `find`, but the result comes after the push. The build chose (e) because (d) was not possible.
- D-12: (a) change only the prose that the change makes false — a small diff; (b) sweep every issue number from the suite — a separate cleanup. The agent chose (a) because the repo asks for surgical changes.
- D-13: (a) exempt and `holds` — only the review checks the header text; (b) a selftest that greps the header — proves only that the words are there. The operator approved (a), which the agent proposed because the repo forbids tests that check only that prose is present.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: exempt — the header is prose that a person reads (D-13)
AC-2: with a `find` that has no `-newermB` and a transcript appended after the plan write, the gate exits 0 and its warning names the missing `-newermB`; t3c, t3d, t3e, t3f and t3p expect the same on such a `find`, and today's results elsewhere
AC-3: holds — a `find` that fails on every call makes the gate exit 2 with `candidate scan failed`, never the text for no fresh plan

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The warning where `find` has no `-newermB` | decided (D-7) |
| S-2 | The block message for a broken scan | decided (D-6) |
| S-3 | The other warnings and the ledger verdict | decided (D-8) |
| S-4 | The hook's header | decided (D-9) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written, then amended with the chosen option and two criteria from the review. spec-reviewer: needs a small addition. Its blocker is resolved in D-6 and its warnings in D-4 and D-11. The probe found no blocking gap. Its one guess-point is resolved in D-12.

Split: not split. The change is one hook and its suite.

Explore: done. Read the hook, its suite, the plan-interview skill, the Claude Code hooks reference and changelog, and the GNU and busybox sources of `find`. A scratch copy of the hook and the suite proved D-6, D-10 and D-11.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12.

Post-merge scan: no post-merge AC.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
