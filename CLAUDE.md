# second-shift — repo conventions

This repo is the second-shift marketplace. It consumes itself as a smoke test.

## The guiding light: no silent decisions

*"Model for intelligence, harness for law, ledger for memory."* In plain words: *"No silent
decisions. Every material decision names who made it — the ticket, a human's answer, the
codebase, an explicit deferral, or the agent under your standing delegation — and a departure from
the record is written down, never buried. Ask, build and review all serve that one
idea; we hold that the asking is the make-or-break step."*

Only the operator queues or launches the lane in this repo. A session never applies
`ready-for-dev` (intake slices use the no-queue-label form) and never runs `run.sh` or
`/dev-pipeline:run` on a ticket the operator has not queued; on the scheduler's exit 3 it stops.

## Never edit release artifacts in a feature PR

Do not write `version` in `plugins/*/.claude-plugin/plugin.json` or `metadata.version` in
`.claude-plugin/marketplace.json`. The release writes both, and the release notes
([`docs/releasing.md`](docs/releasing.md)). This binds every contributor, a pipeline run included:
never bump a version or append a changelog entry "to follow repo convention". In a plugin manifest
only `version` is frozen; the other fields are freely editable.

## Every `plugins/**` PR needs a `Changelog:` trailer

It goes in a commit body, any commit of the branch:

```
feat(dev-pipeline): the quality pass now reverts on red

Changelog: the advisory quality pass resets the worktree when its safety-net
  re-verify fails, instead of leaving a half-applied refactor.
  Migration: if you reset the worktree by hand after a red pass -> stop doing it.
```

Write one `Migration: if you <case> -> <action>` for each case, at most 200 characters, or
`Migration: none` when nobody has to act. Each one is a row of the What to do table on the release
page. Use `Changelog: none` when nothing is consumer-visible. After the commit and before the push,
run `bash scripts/check-changelog-trailer.sh origin/main`: it refuses another form.

## Commit verbs decide the version bump

| Commit | Bump |
| --- | --- |
| `BREAKING CHANGE:` footer, or `type!:` | major |
| `feat:` | minor |
| everything else (`fix:`, `docs:`, `test:`, `chore:`, `refactor:`) | patch |

Use the honest verb. Here the AI tooling is the product, so a new capability is `feat:`; typing
it `chore:` silently downgrades a minor release to a patch. The "AI-infrastructure changes take
`chore(scope):`" rule belongs to product repos, where AI tooling is incidental.

The verb goes on the PR title. Merges are squash-merges, so `derive-release.sh` reads the PR
title as the commit subject: a verb that sits only on a branch commit is lost, and a verbless
title derives a patch. A `BREAKING CHANGE:` line in the body still derives a major.

## A change that people notice lands with a test

A change needs a test when it affects something that a user or a run would notice. Something is
noticed when it changes one of these:

- a result
- an exit code or a slug
- a message that someone acts on
- a write to git or the tracker
- what a session may do, or is told to do by the scheduler

A message counts because it appears, when it appears and for the value in it, not for its words.
Extend a present case before you add one.

Wording and small helper changes need no test. For `plugins/dev-pipeline/skills/run/run.sh`, a
change that is noticed lands with a `run*-selftest.sh` case that fails without it.

When a spawned session cannot run as launched (a prompt it cannot answer, a missing grant, a wrong
flag), the fix lands in `run.sh` under that same rule, never only in a wrapper or a one-off launch.

## Comments: default to none

Names and tests carry the *what*. Keep a comment only when it holds something the code cannot
show: why, a constraint, a spec quirk, a workaround, a known ceiling. This binds the prompt and
shell files too, where restating the next line in prose is the usual drift.

No ticket archeology: no issue numbers, ticket keys, AC-n or decision ids, or origin stories in
code, comments, test titles, docs or commit messages. A conventional commit says what changed,
not which ticket asked for it. The PR body is the ledger's one link: its `Closes` line and its
record-row citations stay. Anywhere else, the exception is a reference the reader cannot do
without, and it is rare.

A suite's own case labels (`[F7]`, `(ll-q)`) are not ticket ids: they name a case that lives in
the tree, so a reader can follow them. `scripts/check-no-archeology.sh` enforces the rule on the lines
that a branch adds to scripts, workflow files, top-level docs, plugin markdown, the config schema and
workflow templates. It does not read tests, evals, examples or fixtures. An example id is red too, so
write a placeholder such as `AC-n`.

## Surgical changes

Every changed line traces to the request. Match the style around it, even where you would write
it differently.

- Do not improve, reformat or refactor adjacent code, comments or prose the task does not need.
- Remove what your own change orphaned: imports, variables, functions, a selftest case. Dead code
  that was already there is named in the report or filed, never deleted.

## Intake

- The blind fan-out runs on every intake. A subagent has no Workflow tool, so a session that hands
  an intake to one runs the fan-out itself and passes the pool on. A record that says
  `Fan-out: failed` is launched only on the operator's word.
- A new stop, refusal, automatic cleanup or text that every session loads is the operator's
  decision, never a delegated row. The question names one observed case that only this part
  covers, and what Claude Code or the system already does. With no such case, the part is left out.
- A ticket that removes something says, for each part, what a person or a consumer's session can
  do with it today, and the search that shows it. Skill text that offers a part on demand counts
  as a use. When fewer lines are the only gain, one option is to close the ticket.

## Where agents work

<!-- LOCKSTEP-BEGIN agent-copy-rule -->
```markdown
- Agents work in the checkout or git worktree that they were given, and they can install dependencies there. They read another branch with `git show <ref>:<path>`. When they need a second tree, for example to run another branch, they make a git worktree outside the temp and scratch folders, never a copy or clone of the repo. Before they report, they remove each worktree that they made, or report its path when it holds work to keep. Copies that a shipped script or test makes are not covered.
```
<!-- LOCKSTEP-END agent-copy-rule -->

## Verification

```bash
find . -name node_modules -prune -o -name '*.sh' -type f -print0 | xargs -0 shellcheck -e SC1091,SC2015,SC2181
find . -name node_modules -prune -o -name '*.json' -type f -print0 | xargs -0 -n1 jq empty
SKIP_STRESS=1 bash tools/run-selftests.sh --full
```

Run one suite with `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash <suite>`, and single cases of a
`run*-selftest.sh` suite with `SELFTEST_CASES="<case> <case>"` before `bash`.

The third line takes minutes. A lane build (`run.sh`) runs the test files that it changed, and the
scheduler runs the sweep in every round. In an interactive session a
foreground `Bash` call is reaped at 2 minutes whatever its `timeout`, so run it as
`nohup <cmd> > <log> 2>&1` under `run_in_background` (a bare `&` is reaped too).

In an interactive session the sweep gates nothing. CI runs it on every PR, so commit, push, open
the PR and report without waiting for it; a sweep still running is a line in the report, with its
log path. Never poll for it: a backgrounded command re-invokes the session when it exits.

The runner's options, and the cleanup after a killed sweep:
[`docs/testing.md`](docs/testing.md#how-the-sweep-runs).

CI discovers suites by glob, so a new selftest needs no registration. CI is model-free by design
(no API-billed calls).

Every shipped agent is named by a dispatcher (a skill, workflow or hook) and every schema config
key is read outside the lints, tests and docs. `scripts/check-dispatchers-and-readers.sh` enforces
it and holds its exceptions, each with a reason.

### Adding or changing a test

The tier map (where a new guard goes), the scenario-first rule, the no-prose-presence-guards and
no-mirror-harnesses rules and the mjs-seam grep exception live in the `writing-tests` skill, which
loads when you touch a test. All the rules, with the runtime shim: [`docs/testing.md`](docs/testing.md).

A `*-selftest.sh` suite that takes about ten seconds or more goes on the list in `tools/slow-suites.txt`.

## Other references

- Release process: [`docs/releasing.md`](docs/releasing.md), the checklist of record.
- Enforcement principles: [`docs/pipeline-manifesto.md`](docs/pipeline-manifesto.md), P1–P10 and
  the trust boundary. A judgment aid, not a gate.
