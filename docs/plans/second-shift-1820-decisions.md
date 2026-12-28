# Decision record — #1820 The session sweep splits one cause into many problems, and lists values that are not secrets

Receipt: v8

## Summary

The sweep names a refusal by the command that ran, and groups the forms of an often-denied command. It no longer lists times and step names as secrets. Each problem shows its dates and plugin versions.

Open regions: OR-1, which command names a refusal that holds no often-denied command.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the deny rule of a refusal comes from | From the refused command: the present list of often-denied commands also takes the forms that start with a listed one and a dash, such as `git merge-base`. The search for them covers the whole call, wrappers and substitutions included, and the first one in the call counts. The sweep reads no permission settings. From: F-4, F-5, F-8, F-25. Departs from the ticket's requirement 1: it wanted a group by the deny rule when one is known. Here the rule is inferred, because no refusal records it. | user-answered | intent |
| D-2 | When a value after a secret-like name is no secret | When the value as a whole is a date and time, whatever its name. Also when the name is exactly the step name `secret-scan`, written in small letters with a dash, an underscore or a space, and with nothing before or after it. A known token shape stays listed in both cases. From: F-19, F-20, F-21, F-27 | user-answered | intent |
| D-3 | What happens to a ruling whose problem gets a new id | The problem counts as new once, and the operator rules again. This holds for refusals and for `secret in the logs`, whose key uses the same name. No ruling is moved. From: F-13, F-15, F-26 | user-answered | intent |
| D-4 | Which dates a problem shows | The first date is the oldest one of all sweeps, from the history and this sweep. The last date is the newest hit of this sweep. A row with no hit in this sweep takes it from the history. A hit with no time is left out, and a date with no hit left shows `unknown`. From: F-11, F-17, F-30 | user-answered | intent |
| D-5 | Which plugin versions a problem shows | The versions that ran in the sessions with its hits. The choice is made once for each problem: when none of its sessions shows a version that ran, the versions that they name count, marked `mentioned`. Else `unknown`. From: F-12, F-29 | user-answered | intent |
| D-6 | The name of a refusal that holds no often-denied command, when the call starts with a quoted substitution, a quoted program path or a wrapper | OR-1. Owner: the operator, at the next sweep. | deferred | open |
| D-7 | Whether a refusal records the rule | No. It records the source of the rule only. The proof is a count over the refusal lines of 30 days on this machine. run: `python3 count.py` → 79 of 79 deny texts name the command and no rule, and the reason is `rule:userSettings` or `rule:cliArg` | codebase-derived | fact |
| D-8 | What reads nested quotes today | `commandsIn` in the same file reads a substitution with quotes inside, and it removes comments. `shapeOf` does neither. run: `grep -n "QUOTED_TEXT\|function commandsIn" plugins/audit-toolkit/skills/sweep/tools/sweep.mjs` → lines 449 and 458, and 708. From: F-1, F-2, F-3 | codebase-derived | fact |
| D-9 | Where the date and the versions of a hit are today | A stored hit has a time. The versions stand only in the digest of the session. The history has a date for each hit and no version. run: `grep -n "pluginVersions\|time: time" plugins/audit-toolkit/skills/sweep/tools/sweep.mjs` → lines 1355 and 1434. From: F-10 | codebase-derived | fact |
| D-10 | The instructions of the sweep | `SKILL.md` says what the new fields mean, and that a last date before a fix is no new hit. run: `grep -c "last date" plugins/audit-toolkit/skills/sweep/SKILL.md` → 0 | codebase-derived | fact |
| D-11 | The new fields of a candidate | Inputs: none — the script takes no new argument. Outputs: each candidate gets a first date and a last date, as `YYYY-MM-DD` in UTC, and its plugin versions. The build picks the field names, and `SKILL.md` names them. Errors: none — a stored sweep without the fields still gives a report. run: `grep -n "stored?.version !== FORMAT" plugins/audit-toolkit/skills/sweep/tools/sweep.mjs` → line 1999 checks the format number only. From: F-17 | codebase-derived | fact |
| D-12 | What reads the commands of a refused call | A new function in `sweep.mjs`, `simpleCommands`, that reads the call one character at a time and gives its commands in the order of the text. `commandsIn` stays as it is, so no other detector changes. From: F-1, F-2, F-3. Added in build: a new function, because `commandsIn` misses a substitution inside a longer quoted text and keeps no order, and D-1 needs both. | user-delegated | intent |

Options weighed:

- D-1: (a) No new mechanism: extend the present list — a rule for a command that is not on the list is grouped by the command, not by the rule; (b) read the permission settings — it can name each rule, but it reads new files and judges old refusals by the rules of today. The operator (user-answered) chose (a) because it is the smaller change and fits what was seen.
- D-2: (a) the shape of a time, and the exact step name — a password right after the words `secret-scan` is missed; (b) the name only — a real value after such a name is missed, and a time after another name stays listed. The operator (user-answered) chose (a) because it hides the fewest real values.
- D-3: (a) No new mechanism: count as new once — one more ruling for each changed problem on each machine, rotated secrets included; (b) the secrets keep their ids — two naming functions, and wrong names stay; (c) move the old rulings — the most code, for one use. The operator (user-answered) chose (a) because #1815 did the same.
- D-4: (a) the first date from all sweeps — it starts again when a problem gets a new id; (b) from this sweep only — an old problem looks a few days old. The operator (user-answered) chose (a) because an old problem must look old.
- D-5: (a) both kinds, with a mark — the reader sees which ones are a guess; (b) only versions that ran — many problems of the lane say `unknown`; (c) as in the digests today — a guess looks like a fact. The operator (user-answered) chose (a) because it shows the most and still says what is a guess.
- D-12: (a) extend `commandsIn`, at `plugins/audit-toolkit/skills/sweep/tools/sweep.mjs:708` in the baseline — the hits of the detectors that use it change too; (b) a new function beside it — a second reader of shell text in one file. No new mechanism: none found — search `grep -n "^function .*(command" plugins/audit-toolkit/skills/sweep/tools/sweep.mjs`. The nearest one is `commandsIn` as it is: it misses the `git merge` in `echo "at $(git merge x)"`, and does not say which of two denied commands is the first. The build chose (b) because it gives what D-1 asks and changes no other detector.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | The name of a refusal that holds no often-denied command, when the call starts with a quoted substitution, a quoted program path or a wrapper | reversible-default-and-flag |

OR-1 default: it never applies to a call with an often-denied command, which D-1 names. A command in a quoted substitution names the refusal when no other command stands before it, so `OUT="$(gh pr list)"` gives `gh pr`. A wrapper such as `sudo` names the refusal as today, and a quoted program path is skipped as today. The intake session chose this default. To reverse it, change one function. Changed keys then count as new once more.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: a refused call such as `N="$(grep -cE "a|j1|B10" x.md)"; echo "$N"` gives a key with `grep`, and a separator or an apostrophe in a comment changes no key
AC-2: refusals with the reason `rule:userSettings` of `git merge x` and of `git merge-base a b`, each after another first command, are one problem, also behind `timeout 60` and in a quoted substitution after another command
AC-3: an ISO time, with and without milliseconds or an offset, is not listed after `credential_expires_at` or after another secret-like name, and a random value after that name is listed
AC-4: a long value after `secret-scan` is not listed, a known token shape after it is, and a random value after `secret_scan_token` is
AC-5: candidate and report row show the first date of an earlier sweep, the last date of this one, and versions that ran, versions marked `mentioned`, or `unknown`
AC-6: a stored sweep without dates and versions gives a report with exit 0

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The key of a refusal | decided (D-1) |
| S-2 | The list "Secrets to rotate" and the secrets of a candidate | decided (D-2) |
| S-3 | Dates and versions in `candidates.json` | contract (D-11) |
| S-4 | Dates and versions in the report | decided (D-4) |
| S-5 | Problems that come back with a new id | decided (D-3) |
| S-6 | The digests | out-of-scope — the ticket changes the problems, not the digests |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with three requirements. spec-reviewer: one blocker, the source of the deny rule, closed by D-1. The requirements became AC-1 to AC-6. The implementability probe ran on the finished record: six guess-points, all settled in D-1, D-2, D-4, D-5 and OR-1.

Split: not split. One script, its test and its skill text.

Explore: done. Read the naming, the secret detector, the history and the report. Counted the refusal texts of 30 days on this machine.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: refusal-key-probe opus 6 · provenance-of-facts opus 6 · ruling-history-walk opus 6 · secret-detector-both-ways opus 6 · premortem opus 6
Tally: rows added 9 · snapshot claims overturned 0 · questions added 1 (D-5)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | refusal-key-probe | A quoted substitution with quotes inside gives a wrong key (`sweep.mjs:449`) | already-had | already had — D-8 |
| F-2 | refusal-key-probe | A separator or an apostrophe in a comment gives a wrong key | new | became D-8 |
| F-3 | refusal-key-probe | The second reader is right for 43 of 54 forms, the present one for 22 | new | became D-8 |
| F-4 | refusal-key-probe | Only a reason with `rule:` starts the search for a listed command | new | became D-1 |
| F-5 | refusal-key-probe | The rule never reaches the key | new | became D-1 |
| F-6 | refusal-key-probe | Which command names a substitution, a wrapper or two denied commands | new | became D-6 |
| F-7 | provenance-of-facts | The structured fields name the source of the rule only | already-had | already had — D-7 |
| F-8 | provenance-of-facts | The refusal text is the only other place for the rule | new | became D-1 |
| F-9 | provenance-of-facts | A denial can be filed as the operator's own no | not material | not used — did not hold: no such line with a `rule:` reason in 30 days |
| F-10 | provenance-of-facts | Each hit has a time, but no output shows it | new | became D-9 |
| F-11 | provenance-of-facts | A hit with no time takes that of its session, and the scope of the dates is open | new | became D-4 |
| F-12 | provenance-of-facts | The versions are kept per session, not per hit | new | became D-5 |
| F-13 | ruling-history-walk | A new key drops the ruling | new | became D-3 |
| F-14 | ruling-history-walk | Hits of old problems can join a ruled one | not material | not material — follows from D-3 |
| F-15 | ruling-history-walk | The same name is in the id of a logged secret | already-had | already had — D-3 |
| F-16 | ruling-history-walk | The name of a value is not in the id | not material | not material — D-2 changes no id |
| F-17 | ruling-history-walk | Dates can be computed today, versions cannot | new | became D-4, D-11 |
| F-18 | ruling-history-walk | A fixed problem can come back from an old plugin version | not material | not material — D-5 shows the version |
| F-19 | secret-detector-both-ways | 8 of 12 forms of a time are listed today | new | became D-2 |
| F-20 | secret-detector-both-ways | The step name is listed only with a dash or an underscore | new | became D-2 |
| F-21 | secret-detector-both-ways | Only the shape of a time lost no real value | new | became D-2 |
| F-22 | secret-detector-both-ways | The same value can be real after one name and false after another | not material | not material — D-2 uses the exact step name |
| F-23 | secret-detector-both-ways | A false and a real value can share one problem | not material | not material — the false one leaves with D-2 |
| F-24 | secret-detector-both-ways | No present test covers a time or a step name | already-had | already had — AC-3 and AC-4 ask for them |
| F-25 | premortem | The rule is a guess, and `git merge-base` splits | new | became D-1 |
| F-26 | premortem | A rotated secret comes back | new | became D-3 |
| F-27 | premortem | A filter by name hides a real value | new | became D-2 |
| F-28 | premortem | A wider group hides new refusals | not material | not material — a known group asks again when it grows |
| F-29 | premortem | A version that did not run is shown | new | became D-5 |
| F-30 | premortem | The first date is only that of the period | new | became D-4 |

### Snapshot

    | ID | Decision | Resolution so far |
    | --- | --- | --- |
    | D-1 | Where the deny rule of a refusal comes from | open: infer it from the command, or read the permission settings |
    | D-2 | When a value after a secret-like name is no secret | open: by the shape of a time and by the exact step name, or by the name alone |
    | D-3 | What happens to rulings whose problem id changes | open: count as new once; whether the secret problems keep their ids |
    | D-4 | Which dates and versions a problem shows, and where | open: first and last hit of this sweep, versions of the sessions with those hits, in candidates and report |

    Facts held:
    - shapeOf removes quoted text with a pattern that fails on nested or escaped quotes; commandsIn in the same file handles them.
    - OFTEN_DENIED is anchored, so git merge-base falls back to the first command of the call.
    - A refusal records only the source of the rule (rule:userSettings), never its text. The masked candidates show no rule text.
    - Problem ids hash the reason and the command name. shapeOf also feeds the ids of "secret in the logs".
    - A named value of 20 or more mixed characters is listed; a known token shape is found by a separate pass.
    - #1815 is merged; its key changes counted as new once.

</details>
