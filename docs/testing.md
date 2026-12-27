# Testing

The rules for a test in this repo, and where a new one goes. CI calls no model, so no tier here needs an API key.

## How the sweep runs

```bash
SKIP_STRESS=1 bash tools/run-selftests.sh --full
```

It runs every `*-selftest.sh`, several at a time. The header of the script has its flags, variables and exit codes.

- **Without `--full`** the suites in `tools/slow-suites.txt` are left to CI. A suite that takes about ten seconds or more goes on that list.
- **`SELFTEST_CHANGED_FROM=origin/main`** also runs each slow suite that the branch changed. A slow suite that the branch did not change stays with CI, also when the script that it tests changed.
- **`SELFTEST_BASH=/bin/bash`** runs the suites under bash 3.2 on a Mac.
- **In CI** every pull request except the release PR, and every push to `main`, runs the full sweep on ubuntu. The release PR waits for a green sweep of the `main` commit that it was cut from. The required check is `lint-and-selftests`.
- **On macOS** the full sweep runs only at night, in `nightly-guards.yml`, or by hand with `gh workflow run nightly-guards.yml`. So a break that only macOS shows can be in `main` for a day.

**A killed sweep** leaves `mktemp` directories behind, and they can turn a later run red in a suite that your change cannot reach. This finds those of the runner and of the scheduler's suites:

```sh
find "${TMPDIR:-/tmp}" -maxdepth 1 -name 'run-selftest*' -mmin +60 -print
```

Before you remove one, make sure that no other worktree on the machine has a run in flight.

## The tier map

| Tier | Where |
| --- | --- |
| Unit | `*-selftest.sh` beside the tool: runs one script on fixtures and checks its exit code, output and state |
| Contract | `scripts/check-*.sh`: copies that must match, the schema, model tiers, frontmatter |
| Integration | `plugins/dev-pipeline/skills/run/run*-selftest.sh`: drives `run.sh` to its end with a fake `claude` and a fake `gh`. Each slice sources `run-selftest-lib.sh` |
| Runtime | `plugins/review-toolkit/workflows/runtime-shim-selftest.mjs`: runs the real Workflow scripts with fakes |
| Replay | `plugins/review-toolkit/evals/review-replay-eval/`: today's review on past pull requests. The operator runs it, never CI. Its harness has suites in CI |

## The rules

- **Test behavior, not text.** A `grep` proves that a file holds characters. Use one only where running the thing is impossible, and say why in the check.
- **Never test a copy.** A test that declares production code again stays green while production changes. For a Workflow script, use the runtime shim.
- **See each new guard fail once.** Break the thing, watch the guard go red, and restore it. When the thing deletes, moves or overwrites files, or sends something out, do this only in a run that is held from outside, as the next rule says, with every send going to a stand-in. Judge it by what it can reach when it is broken, not by where it is meant to write. Otherwise prove it by reading: name the lines, and say why the case would fail.
- **In a suite of a script that deletes, the guard is outside the code under test.** The suite must stay inside its own temp folder also when the script is broken. Stand-in commands first in `PATH` do this when they cover each command by which the script writes or deletes. A redirect (`>`, `>>`) is not a command, so no stand-in catches it. The model for deletions is `plugins/second-shift/hooks/selftest-guard.sh`. It holds only `rm` and `git worktree remove`, not other writes, moves or redirects, so alone it does not hold a run of a broken script that has those.
- **Prefer one composed scenario to many component checks.** Each part can be green against itself while the path is dead. Extend the `run*-selftest.sh` slice beside your change. A slice shares no state with another one.
- **Never plant what a tool can produce.** A value that the harness types in skips the step that writes it. Run a fake instead. Where no production tool owns the call, say so at the assertion.
- **A case that pins wrong behavior says so at the assertion:** what happens, what was meant, why it is not fixed here, and that the case should flip.
- **Green here is not green where it ships.** An installed plugin has no git repo above it, and its siblings sit behind a version folder.
  - A fixture makes its own repo, with `git init` in a `mktemp -d`.
  - A path into another plugin goes through a search, never a fixed number of `../`. The model is `resolve_sibling_plugin_root()` in `plugins/review-toolkit/scripts/plain-review-tools.sh`. Give such a path a case that puts the sibling at another version than the caller's.
- **A change to `run.sh` that people notice lands with a case that fails without it.** The list of what counts is in [`CLAUDE.md`](../CLAUDE.md#a-change-that-people-notice-lands-with-a-test).
- **A configured check runs without the scheduler's own variables.** `run.sh` removes each name in `SEAM_SCRUB`, such as `SECOND_SHIFT_CONFIG`, because this repo's check is the sweep itself. A suite that you start by hand gets no such help, so a suite that such a variable can mislead unsets it at its top.

**A golden that another program must confirm** has two rules, because a skipped case reports nothing:

- Give that program its own input format, not the producer's. Convert the input first.
- Run a case that skips without a program once with the real program on `PATH`, before you believe it.

## Dead surfaces

`scripts/check-dispatchers-and-readers.sh` finds an agent that nothing starts and a config key that nothing reads. It cannot trace these two, so check them by hand:

- **Workflow `args`.** Each `args.<name>` that a script reads needs a caller that passes it, and each argument that a caller passes needs a read.
- **Shell flags.** Each flag needs a caller other than its own selftest.

## Two copies of one text

**Inside one plugin, share the text.** Both users ship together.

- A script that writes a prompt reads the text from the skill that holds it, between `<!-- SHARED-BEGIN <name> -->` and `<!-- SHARED-END <name> -->`. `run.sh` does this with `shared_text`.
- Two agents name one skill in their `skills:` line, and Claude Code loads it at their start. It skips a missing skill without an error, so `scripts/check-frontmatter.sh` checks each name.

**Where no file can hold it once, mark both copies.** Put `LOCKSTEP-BEGIN <name>` and `LOCKSTEP-END <name>` around each copy, and `scripts/check-lockstep-pairs.sh` compares them.

- A marker fills its whole line, after an optional `#`, `//` or `<!--`. Text after the name becomes part of the name.
- A name with only one site fails.
- **Deleting both markers of a pair goes unseen.** Look for it in the diff.
- A whole-line marker in a heredoc of a selftest is a real site. Build such a line from a variable.
- The reason for the copy goes above the first marker, never between the markers.
- `docs/plans/` is not compared: a record quotes a block as it was on its day.

These copies sit inside one plugin and stay marked. `plan-decision-ledger`, `plan-table-columns` and `plan-table-rule`: a main session has no way to preload a skill. `receipt-versions`: the lint must not depend on the layout of a document.

**When a document states a fact about the code,** no marker helps. Let a script derive the list from the code and compare it with the document in both directions. It fails on a shape that it does not know. When neither way fits, leave the coupling without a guard.

## Couplings with no marker

Each one was considered. The guard that holds it instead comes last.

- The `config` groups that `review-lead` passes, and the reads in `code-review.mjs`: Case H of `runtime-shim-selftest.mjs`.
- Step 4b of `review-lead`, which starts a silent reviewer once more, and Step 4b-void, which counts on it: review. `check-emit-deadline.sh` holds the deadline.
- The tier map in the `writing-tests` skill and the one here: review. One routes a new test, the other lists the tiers.
- Why a workflow releases the claimed label, in `unclaim-on-close.yml`, the consumer template, the onboard skill, the schema and `docs/onboarding.md`: review. The code of the two workflows is marked.
- The receipt's vocabulary in the intake prose and in `ledger-lint.sh`: `ledger-lint-selftest.sh`. No suite reads the prose, so change both together, write a receipt from the prose and lint it.
- The sentence in the onboard skill that says what an option buys, and the page that it names: review. Keep it one sentence and a pointer.

## The runtime shim

A Workflow script has a top-level `return` and uses globals of the runtime, so node cannot import it. `plugins/review-toolkit/workflows/runtime-shim-lib.mjs` wraps the real script in a function and passes each global as a parameter. Import it, give it a queue of agent answers, and check what the script returns.

- A dispatch without a schema returns text. One with a schema returns an object that is already valid.
- The `meta` block must be a plain literal. Case R of `runtime-shim-selftest.mjs` checks this in the `workflows/` directory of review-toolkit only, and fails when another plugin has one. Add a new directory to its list first.
- `workflow` is the last parameter. Add a new global after it, never before.
- End the test with `process.exit()`. The timers of a dispatch keep node alive for about 15 minutes.
