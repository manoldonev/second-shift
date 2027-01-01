# Decision record — #1879 A build session runs its test suites at the same time

Receipt: v8

## Summary

The build prompt of `run.sh` tells the session to run its test files in one command, so that they run at the same time. One printed line changes. Which tests a build runs stays as it is. `tools/run-selftests.sh` and `CLAUDE.md` stay as they are.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What every build session is told | Run only the suites that the change touches, and run several at the same time in one command. | user-answered | intent |
| D-2 | The exact text | Only the line of `build_prompt` that starts "Run each test file that you changed" changes. Its text is the one under "New text" below. The part from "When the runner takes one file per call" to the end is printed only when there is a scratch directory. All other lines stay, also "Reproduce a red test file on its own." and the line on the configured test command. From: F-7, F-16, F-21 | user-delegated | intent |
| D-3 | How this repo's suites run together | From a script that the session writes in the scratch directory. `tools/run-selftests.sh` gets no list of suites. run: `bash tools/run-selftests.sh tools/run-selftests-selftest.sh` → `unknown argument`, exit 2. From: F-2 | user-delegated | intent |
| D-4 | How many files at the same time | At most four from such a script. Four is the default of `tools/run-selftests.sh`. For a runner that takes several files the prompt gives no number: its default or the repo's config decides. A repo can set its limit only as a flag of its test script, for example for a shared test database. So the prompt says to keep to that. run: `jq .scripts package.json` in consumer repos → two jest repos have `--runInBand` in a script and no limit in the config. From: F-2, F-11, F-23, F-27, F-28, F-29 | user-delegated | intent |
| D-5 | Same result side by side as alone | Yes, for the 21 suites measured on one Mac with one build. 16 of them ran at four at a time and the others at eight. Each pass was green, as alone. Eight suites took 528 seconds alone, and 171 and 233 at four. Two builds at once were not measured. run: `grep -E '^(alone\|j4\|j8\|heavy)' results.txt \| grep -c 'rc=1'` → 0. From: F-25, F-27 | codebase-derived | fact |

New text, as the prompt prints it with a scratch directory (D-2):

> Run each test file that you changed, and each test file that covers the behavior you changed, by its name, with the repo's test runner. When the runner takes several files, give it all of them in one command, so that it can run them at the same time: separate commands run one after another, also when you send them in one turn. When the repo's own test script runs its files one at a time, run yours one at a time too, still in one command. When the runner takes one file per call, run the files from one script in the scratch directory: at most four files at the same time, one log per file, and an error exit when a file fails. When such a call is refused, write it to a script in the scratch directory and run that script.

Options weighed:

- D-1: (a) a sentence in the build prompt that says both — every build session loads it. The operator was shown no other one, so it stands as the only viable option. The operator (user-answered) chose (a). Operator: "YES"
- D-2: (a) change the line that says "on its own" — one line changes, and no other line contradicts it; (b) add a paragraph — the old line still says one file per command; (c) the sentence without the part on a script — a repo whose runner takes one file gets no answer, and a script that ends in a bare `wait` is green when a suite is red. The agent (user-delegated) chose (a) because it leaves no contradiction.
- D-3: (a) No new mechanism — a scratch script with `xargs -P 4`, which ends with an error when a suite fails, but each session writes its own; (b) `tools/run-selftests.sh` takes suite paths — one tested way with one log block per suite, but it adds an input to the runner, a test and a line in `CLAUDE.md`. The agent (user-delegated) chose (a) because it delivers the ticket, and builds of the same days already ran suites this way.
- D-4: (a) at most four — the default that CI uses, measured green; (b) no number — sessions picked 4 to 8 or no limit, and several builds can share the machine; (c) a number for every runner — it can override the limit that a repo sets for its test database. The agent (user-delegated) chose (a) because eight gained less than four did, and some suites have a clock limit that a loaded machine can break.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: the prompt of an unattended build (case cs8 of `run-audit-selftest.sh`) and of a hand-off build (case cs9) both tell the session to give a runner that takes several files all of them in one command, that separate commands run one after another, and to run them one at a time when the repo's own test script does
AC-2: the unattended prompt (case cs8) tells the session to run the files of a one-file runner from one script in the scratch directory, at most four at a time, with one log per file and an error exit when a file fails, and keeps the sentence on a refused call, and the hand-off prompt (case cs9) has neither
AC-3: both prompts name the test files that the session changed and those that cover the behavior it changed, and the line no longer says to run each of them on its own

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The test line in the prompt of an unattended build | decided (D-2) |
| S-2 | The test line in the prompt of a hand-off build | decided (D-2) |
| S-3 | The arguments of `tools/run-selftests.sh` | out-of-scope — they do not change |
| S-4 | The refusal text of `lane-permission-hook.sh` | out-of-scope — it answers a refused chain, and a script needs none |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: unattended. The ticket had no criteria, so this intake wrote AC-1 to AC-3 into it. spec-reviewer: no blocker and 2 warnings. Both held, and AC-1 and AC-2 were corrected. Plan questions: 1 point. Changed: 1 (D-4, and with it D-2 and AC-1). implementability-probe: complete, 3 criteria covered, no guess-point.

Split: not triggered. One line of one prompt and two present test cases.

Explore: done. Read `build_prompt`, the grants and the hook of a build, `tools/run-selftests.sh` with its history, the cases that read the prompt, and the transcript of the slow build.

Fan-out: ran — 30 items, see Fan-out. The lens side-by-side-probe reached the 30-minute limit in the first run and finished in a second one.

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: what-builds-really-ran opus 6 · premortem opus 6 · command-path-in-the-lane opus 6 · literal-reader-elsewhere opus 6 · side-by-side-probe opus 6
Tally: rows added 4 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | what-builds-really-ran | The 62 minutes were six calls of one turn, and each call also ran its own suites one after another (transcript of build 1.1 of #1876) | already-had | already had — D-2 |
| F-2 | what-builds-really-ran | Three builds of the same days already ran suites together from a script, with no limit, 4 and 8 | new | became D-3, D-4 |
| F-3 | what-builds-really-ran | Separate test commands of one turn never overlapped in 28 build sessions | already-had | already had — D-2 |
| F-4 | what-builds-really-ran | A change of `run.sh` covers all 22 `run*-selftest.sh` suites, so most of the time went to suites that the PR did not edit | not material | not material — the ticket keeps which suites run |
| F-5 | what-builds-really-ran | Repeated runs cost about 10 minutes in #1876 and 20 in #1870 | not material | not material — repeats are outside this ticket |
| F-6 | what-builds-really-ran | CI used two machines, and the times of suites side by side were near those alone | not material | not used — another commit per measurement, D-5 has its own |
| F-7 | premortem | A script with `&` and a bare `wait` exits 0 when a suite fails | new | became D-2 |
| F-8 | premortem | Builds that ran suites together still needed 10 to 16 minutes for most of the slow suites | new | named in the ticket's Out of scope |
| F-9 | premortem | The new sentence can contradict the lines on one command per call and on a trailing `&` | already-had | already had — D-2 |
| F-10 | premortem | Two builds that run `run-detach-selftest.sh` at one moment can disturb each other (`run-detach-selftest.sh:100`) | not material | not material — needs two builds, named in the report |
| F-11 | premortem | Each session picks its own number of suites, from 4 to 8, and seven at a time slowed each suite | new | became D-4 |
| F-12 | premortem | `tools/run-selftests.sh` leaves a slow suite out when only the script under test changed | already-had | already had — D-3 |
| F-13 | command-path-in-the-lane | The hook refuses `a & b & wait`, a list with `;` and a pipe to `xargs`, and one refusal says one at a time | not material | not material — a script in the scratch directory needs no such form |
| F-14 | command-path-in-the-lane | A script in the scratch directory is granted, and builds ran suites together from one | already-had | already had — D-3 |
| F-15 | command-path-in-the-lane | The slow build lost time between its commands and inside each of them | already-had | already had — D-2 |
| F-16 | command-path-in-the-lane | Only a script that keeps each exit code names the red suite with its own log | new | became D-2 |
| F-17 | command-path-in-the-lane | `tools/run-selftests.sh` refuses a suite name | already-had | already had — D-3 |
| F-18 | command-path-in-the-lane | A vitest or jest call with several files has no grant, and the hook sends it to a scratch script | already-had | already had — D-2 |
| F-19 | literal-reader-elsewhere | The Run each test file line says one file per command, in every round | already-had | already had — D-2 |
| F-20 | literal-reader-elsewhere | A hand-off build has no sentence on a scratch script | already-had | already had — D-2 |
| F-21 | literal-reader-elsewhere | A bare `wait` gives exit 0 for a red suite, and `xargs` does not | new | became D-2 |
| F-22 | literal-reader-elsewhere | The Claude Code docs say that Bash calls of one turn run one after another | already-had | already had — D-2 |
| F-23 | literal-reader-elsewhere | In a jest repo with one test database, one call can put two database files side by side for the first time | new | became D-4 |
| F-24 | literal-reader-elsewhere | In a monorepo with a config per package, the prompt does not say what the one command is | not material | not material — one call per package works as today |
| F-25 | side-by-side-probe | Sixteen suites gave the same green result together as alone | new | became D-5 |
| F-26 | side-by-side-probe | Two copies of `run-detach-selftest.sh` that start 5 seconds apart can fail each other (`run-detach-selftest.sh:100`) | not material | not material — needs two builds at once, named in the report |
| F-27 | side-by-side-probe | Eight suites took 528 seconds alone, 171 and 233 at four at a time, 135 and 137 at eight | new | became D-4, D-5 |
| F-28 | side-by-side-probe | Six assertions have a clock limit, so a loaded machine can turn them red | new | became D-4 |
| F-29 | side-by-side-probe | Lanes overlap on one machine, and nothing shares a limit between them | new | became D-4 |
| F-30 | side-by-side-probe | Two suites take a random port and do not check that it is free | not material | not material — no clash was seen |

### Snapshot

    The brief of this intake named the lens reports and a list of recommendations, so the session read them first. This snapshot therefore holds only what the ticket, the code and the session's own commands show. The items that it shares with a lens are not counted as the lens's gain.

    Register:

    - Text: the build prompt tells the session to run its test files in one command. The operator approved that text.
    - Sentences: only the "Run each test file" line of `build_prompt` says "on its own, with the repo's test runner".
    - Way to name suites: `tools/run-selftests.sh` refuses a path. A present tool, `xargs -P` in a scratch script, runs files together and ends with an error when one fails.
    - Limit: four at a time, the default of `tools/run-selftests.sh`.
    - Same result side by side: not known from the code. It needs a measurement.
    - Test: the cases cs8 and cs9 of `run-audit-selftest.sh` read that line in the two prompts.

    Facts:

    - The six calls of the 62-minute turn came back one after another, and each call ran its own suites in a loop.
    - The build gets `Bash(bash $WT/*)` and `Bash(bash $SCRATCH/*)`, and background tasks are off.
    - A hand-off build has no scratch directory.

</details>
