# Decision record — #1438 shakedown: a yes to Start? is not recorded, so the guard denies every change

Receipt: v6

## Summary

After the operator answers yes to `Start?`, the shakedown guard must let changes through. Today a hook that should run once runs on every tool call, and it deletes the yes each time. The build removes that hook. The yes is then stored per Claude Code process, so a resumed session starts without an old yes.

Open regions: OR-1, an old Claude Code version that gives hooks no process id. The default is that an old yes counts there until `Start?` is asked.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What drops an old yes when shakedown starts again in a resumed session | The state file's name holds `CLAUDE_PID` beside the session id, so a new process never sees an old yes. The `new-run` hook, its frontmatter entry and its code go away. After a `/resume` away and back inside one process, an old yes can count until `Start?` is asked. The operator accepts this. The selftest sets `CLAUDE_PID` itself. Its resumed-run cases send another id and still expect a deny. run: `cat probe/pid.log` → the same id for the hooks of one process, another id after `--resume`. From: F-5, F-7, F-26 | user-answered | intent |
| D-2 | What an `answers` object without the `Start?` key records | Today's rule stays: it is not a yes. The half of AC-4 that tests another key is dropped too. Departs from AC-2: the ticket asked that "An `answers` object without the `Start?` key records `unreadable`, never `stop`", and AC-4 and the Proposal asked for a test of it. This row drops them. | user-answered | intent |
| D-3 | Whether the guard writes a diagnostic file | No. The session transcript stays the diagnostic source. Departs from AC-3: the ticket asked that "The guard writes the shape of each `PostToolUse` input it reads for `AskUserQuestion`" to a diagnostic file. This row drops it. | user-answered | intent |
| D-4 | Where the live run from the ticket's comment goes | It is the post-merge check PM-1 in the ticket. No diff can show it, because a person must answer `Start?`. | user-answered | intent |
| D-5 | Why the yes disappears | Claude Code removes a `once` hook only when its matcher equals the tool name. The guard's matcher is `*`, so `new-run` runs on every call, on a first launch too. run: `grep -a -c 'u.matcher===n\|\|n===""' ~/.local/share/claude/versions/2.1.336` → 1 | codebase-derived | fact |
| D-6 | What happens when the hook gets no `CLAUDE_PID` | Deferred under OR-1. Owner: the operator. Resolve it when a user on Claude Code before 2.1.214 reports it. | deferred | open |
| D-7 | Why the selftest passes with the bug | After a yes it runs only the second registered `PreToolUse` command, never `new-run`. run: `grep -n 'registered PreToolUse' plugins/review-toolkit/skills/shakedown/tools/shakedown-guard-selftest.sh` → line 31, `PRE="$(registered PreToolUse 2)"` | codebase-derived | fact |
| D-8 | Where users read that an old yes can still count | `docs/privacy.md`, in its list of what the hooks do not catch. It gets both cases: a `/resume` away and back inside one process, and Claude Code before 2.1.214. run: `grep -c 'do not catch' docs/privacy.md` → 1 | codebase-derived | fact |

Options weighed:

- D-1: (a) `CLAUDE_PID` in the state file's name — one line changes, and it covers a crash or a kill, but not a `/resume` away and back inside one process; (b) a `SessionEnd` hook — covers that `/resume`, but not a crash or a kill, and costs a new hook entry; (c) both — covers each case, at the cost of two mechanisms for one rule; (d) No new mechanism: delete `new-run` and add nothing — loses the protection from each launch after a resume until `Start?` is asked. The operator first chose (b). The operator chose (a) when the question was asked again, because it is the smallest change and its input is proven live.
- D-2: (a) No new mechanism: drop AC-2 — loses the question about each change if Claude Code ever changes the key; (b) narrow AC-2 to a `Start?` dialog with a non-empty answer under another key — one more branch and its tests; (c) AC-2 as written — changes safety tests that need a deny. The operator chose (a) because no observed run needs it.
- D-3: (a) No new mechanism: drop AC-3 — loses the input exactly as the hook got it; (b) keep AC-3 — a second stored file with its own cleanup, which holds question texts. The operator chose (a) because this bug was diagnosed without the file.
- D-4: (a) a post-merge check — the fix merges before a live run proves it; (b) an acceptance criterion — the review cannot pass it from the diff. The operator chose (a) because nothing in the diff can show it.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | Claude Code before 2.1.214 gives hooks no `CLAUDE_PID` | reversible-default-and-flag |

OR-1 default: the guard uses an empty id and does not fail. An old yes then counts after a resume, until `Start?` is asked. The agent chose this default, because the privacy doc already accepts weaker hooks on old versions. Reversing it costs one line in the guard.

## Test intent

ACs: AC-1 AC-4

AC-1: after a yes to `Start?`, the state file reads `yes` and the next change call is allowed, when every `PreToolUse` command that the frontmatter registers runs on each call
AC-4: after a second launch in the same session, the old yes no longer counts, and after a new yes the next change call is allowed, when every `PreToolUse` command that the frontmatter registers runs on each call

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The first change call after a yes | decided (D-1) |
| S-2 | The first change call in a resumed session | decided (D-1) |
| S-3 | A `Start?` answer that the guard cannot match | decided (D-2) |
| S-4 | A diagnostic file | decided (D-3) |
| S-5 | The guard's input and output as a hook | out-of-scope — their shape does not change, and only the skill's frontmatter passes `new-run` |
| S-7 | The list of hook gaps in `docs/privacy.md` | decided (D-8) |
| S-6 | The text of the guard's block and ask messages | out-of-scope — no message changes |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written, with the author's comment. spec-reviewer: implementable, no blockers. The interview settled its AC-2 and live-run gaps. implementability-probe: no blocking guess-point, and 1 became D-8.

Split: not split. The ticket has one deliverable.

Explore: done. Read the guard, its selftest, the skill's frontmatter, the affected session's transcript, the hooks docs and the installed Claude Code.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: the live run from the comment became PM-1

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: hook-runtime-behavior opus 6 · run-identity-signals opus 6 · approval-lifecycle-walk opus 6 · criteria-against-proof opus 6 · premortem opus 6
Tally: rows added 0 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | hook-runtime-behavior | `once` removes a hook only when its matcher is exactly the tool name (probe/hook.log). | already-had | already had — D-5 |
| F-2 | hook-runtime-behavior | The failure reproduces on a first launch with the real guard (probe/guard.sh). | already-had | already had — D-5 |
| F-3 | hook-runtime-behavior | Commands under one matcher run in parallel (probe/hook.log). | already-had | already had — D-5 |
| F-4 | hook-runtime-behavior | The first launch after `--resume` fires no `UserPromptExpansion` hook (probe/relaunch.sh). | already-had | already had — D-1 |
| F-5 | hook-runtime-behavior | Hook commands receive `CLAUDE_PID` (probe/pid.log). | already-had | became D-1 |
| F-6 | hook-runtime-behavior | A `/resume` inside one process may keep the process id (hooks docs). | already-had | already had — D-1 |
| F-7 | run-identity-signals | `CLAUDE_PID` is the same for each hook event of one process (probe/identity). | already-had | became D-1 |
| F-8 | run-identity-signals | The guard's `$PPID` is a new shell on each call (probe/identity/a.jsonl). | already-had | already had — D-1 |
| F-9 | run-identity-signals | Two processes that resume one session share the state file (probe/identity). | already-had | already had — D-1 |
| F-10 | run-identity-signals | A second launch in one process keeps the session id and `CLAUDE_PID` (probe/identity/b-stream.jsonl). | already-had | already had — D-1 |
| F-11 | run-identity-signals | The `once` hook ran on every call of a fresh session (probe/identity/a.jsonl). | already-had | already had — D-5 |
| F-12 | run-identity-signals | Open: does a `/resume` inside one process keep both ids (hooks docs). | already-had | already had — D-1 |
| F-13 | approval-lifecycle-walk | The stored yes has five delete paths, and none is tied to the session's end (`shakedown-guard.sh:89`). | already-had | already had — D-1 |
| F-14 | approval-lifecycle-walk | With `new-run` on every call, each approved run is denied (probe/lifecycle/drive.sh). | already-had | already had — D-5 |
| F-15 | approval-lifecycle-walk | `new-run` protects only the launch after a resume (probe/lifecycle/drive.sh). | already-had | already had — D-1 |
| F-16 | approval-lifecycle-walk | AC-2 as written changes two inputs that the selftest pins as deny (`shakedown-guard-selftest.sh:92`). | already-had | already had — D-2 |
| F-17 | approval-lifecycle-walk | The guard's `$PPID` cannot serve as the process id (probe/lifecycle). | already-had | already had — D-1 |
| F-18 | approval-lifecycle-walk | An unrelated dialog answered `Stop` deletes a valid yes (`shakedown-guard.sh:103`). | not material | not material — the selftest pins it as intended |
| F-19 | criteria-against-proof | AC-1 already holds on the unmodified guard (probe/criteria/seq.sh). | already-had | already had — D-7 |
| F-20 | criteria-against-proof | AC-2 as written turns two selftest cases red (probe/criteria). | already-had | already had — D-2 |
| F-21 | criteria-against-proof | AC-3 logs the wrong event for this cause (`shakedown-guard.sh:114`). | already-had | already had — D-3 |
| F-22 | criteria-against-proof | The selftest already has a second launch, and it did not catch the bug (`shakedown-guard-selftest.sh:110`). | already-had | already had — D-7 |
| F-23 | criteria-against-proof | The selftest finds the hooks by position and pins the `new-run` design (`shakedown-guard-selftest.sh:31`). | already-had | already had — D-7 |
| F-24 | criteria-against-proof | The comment's live run is in no AC and no post-merge check (`receipt.md:24`). | already-had | already had — D-4 |
| F-25 | premortem | After a `/resume` inside one process, an old yes can still count (`shakedown-guard.sh:89`). | already-had | already had — D-1 |
| F-26 | premortem | The selftest inherits `CLAUDE_PID` from whatever runs it (`shakedown-guard-selftest.sh:33`). | already-had | became D-1 |
| F-27 | premortem | With AC-2 as written, a typed reply no longer blocks changes (probe/probe.sh). | already-had | already had — D-2 |
| F-28 | premortem | The `ask` after the first yes may show a second cause (`shakedown-guard.sh:126`). | not material | not used — did not hold: the transcript shows a `timeout 150 node` command |
| F-29 | premortem | The selftest cannot show how often Claude Code runs a hook (`shakedown-guard-selftest.sh:113`). | already-had | already had — D-7 |
| F-30 | premortem | A yes is dropped if an answered dialog carries `afkTimeoutMs` (`shakedown-guard.sh:105`). | not material | not used — did not hold: the transcript's answers have no such field |

### Snapshot

    # Snapshot: #1438 (before the pool)
    
    | ID | Decision | Resolution |
    | --- | --- | --- |
    | S-D1 | What drops a yes that an earlier run of the session left behind, instead of the `once` hook | open: a SessionEnd hook, the Claude process id, or no replacement |
    | S-D2 | What an `answers` object without the `Start?` key records (AC-2) | open: drop, narrow or literal |
    | S-D3 | Whether the guard writes a diagnostic file (AC-3) | open: drop or keep |
    | S-D4 | Where the comment's live-run acceptance goes | open: a post-merge check, or an AC |
    
    Facts:
    
    - S-F1 (code): `new-run` runs `forget`, which deletes the state file, and then continues as the normal PreToolUse guard (shakedown-guard.sh:114).
    - S-F2 (transcript of the affected session): after the second launch at 11:41:23, the `new-run` command ran on each of the five calls with a recorded hook result, the last at 11:57:40. Each result was "ask", exit code 0.
    - S-F3 (transcript): `toolUseResult.answers` was `{"Start?": "yes"}` for all three yes answers.
    - S-F4 (installed Claude Code 2.1.336): the once callback is found only when the registered matcher equals the tool name, or the query is empty. The guard's matcher is `*`, so `new-run` is never removed, on a first launch too.
    - S-F5 (docs): a `once` hook is removed after its first successful run. anthropics/claude-code#95280 is open and reports that it is not.
    - S-F6 (docs): skill hooks are removed on exit, `/clear` and `/resume`. In 2.1.336 the SessionEnd hooks run first, with the skill hooks included, and then the skill hooks are cleared.
    - S-F7 (docs): hooks that match one event run in parallel.
    - S-F8 (code): a second launch replaces an equal hook and does not register it twice.
    - S-F9 (code): UserPromptExpansion, a Skill call and the Start? dialog each already drop the yes. None of them is registered at the first launch after a resume, so only `new-run` covers that launch.
    - S-F10 (spec-reviewer): AC-2 read literally clashes with the selftest cases for `{"answers":{}}` and a free-text reply, which require a deny, and with a `stop` under another key.
    - S-F11 (spec-reviewer): AC-1 passes in today's selftest, because the selftest runs only the second PreToolUse hook after a yes.
    - S-F12 (record of #1425, D-22): after a resume, the skill is started again, and that asks for a new yes.

</details>
