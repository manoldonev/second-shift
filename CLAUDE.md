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

Versions and the changelog are derived at release time. Do not write them.

| File | Who writes it |
| --- | --- |
| `plugins/*/.claude-plugin/plugin.json` → `version` | `scripts/derive-release.sh`, on the release PR |
| `plugins/*/.claude-plugin/release` | `scripts/derive-release.sh`, on the release PR |
| `CHANGELOG.md` | `scripts/derive-release.sh`, on the release PR |
| `.claude-plugin/marketplace.json` → `metadata.version` | `scripts/derive-release.sh`, on the release PR |

CI rejects a feature PR that touches any of them (`scripts/check-frozen-files.sh`). This binds
every contributor, a pipeline run included: never bump a version or append a changelog entry "to
follow repo convention". In a plugin manifest only `version` is frozen; the other fields are
freely editable.

## Every `plugins/**` PR needs a `Changelog:` trailer

The release notes are assembled from commit trailers, so changelog intent lives in the
commit body, not in `CHANGELOG.md`:

```
feat(dev-pipeline): the quality pass now reverts on red

Changelog: the advisory quality pass resets the worktree when its safety-net
  re-verify fails, instead of leaving a half-applied refactor.
  Migration: none.
```

Use `Changelog: none` when nothing is consumer-visible. CI enforces that one of the two is
present (`scripts/check-changelog-trailer.sh`). Trailers are extracted grep-anywhere, so a
trailer in any commit of the branch survives the squash.

## Commit verbs decide the version bump

The bump level is derived from the conventional type:

| Commit | Bump |
| --- | --- |
| `BREAKING CHANGE:` footer, or `type!:` | major for each touched plugin the subject scope names; every touched plugin when it names none |
| `feat:` | minor |
| everything else (`fix:`, `docs:`, `test:`, `chore:`, `refactor:`) | patch |

Use the honest verb. Here the AI tooling is the product, so a new capability is `feat:`; typing
it `chore:` silently downgrades a minor release to a patch. The "AI-infrastructure changes take
`chore(scope):`" rule belongs to product repos, where AI tooling is incidental.

The verb goes on the PR title. Merges are squash-merges, so `derive-release.sh` reads the PR
title as the commit subject: a verb that sits only on a branch commit is lost, and a verbless
title derives a patch. A `BREAKING CHANGE:` line in the body still derives a major.

A breaking PR title scopes every plugin it breaks. The scope is comma-split, and each name
must equal a `plugins/` directory: `feat(dev-pipeline,review-toolkit)!:`. A touched plugin the
scope does not name takes its type's level without the `!`. A breaking commit whose scope names
no touched plugin majors every plugin it touches.

## A `run.sh` change lands with a selftest case

A behavior change to `plugins/dev-pipeline/skills/run/run.sh` lands with a `run*-selftest.sh` case
that fails without it.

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

The scheduler's contract-row ids (`row F3`) and a suite's own case labels (`[F7]`, `(ll-q)`) are
not ticket ids: they name a row of a table or a case that lives in the tree, so a reader can
follow them. `scripts/check-no-archeology.sh` enforces the rule on scripts, workflow files,
top-level docs, plugin markdown, the config schema and workflow templates;
`scripts/no-archeology-baseline.tsv` holds what is still to sweep.

## Surgical changes

Every changed line traces to the request. Match the style around it, even where you would write
it differently.

- Do not improve, reformat or refactor adjacent code, comments or prose the task does not need.
- Remove what your own change orphaned: imports, variables, functions, a selftest case. Dead code
  that was already there is named in the report or filed, never deleted.

## Verification

```bash
find . -name '*.sh' -type f -print0 | xargs -0 shellcheck -e SC1091,SC2015,SC2181
find . -name '*.json' -type f -print0 | xargs -0 -n1 jq empty
SKIP_STRESS=1 bash tools/run-selftests.sh --full --exclude tools/install-topology-selftest.sh
```

The third line takes minutes. A lane build (`run.sh`) runs it in the foreground, with background
tasks off and its Bash timeouts raised to just inside its bound. In an interactive session a
foreground `Bash` call is reaped at 2 minutes whatever its `timeout`, so run it as
`nohup <cmd> > <log> 2>&1` under `run_in_background` (a bare `&` is reaped too).

In an interactive session the sweep gates nothing. CI runs it on every PR, so commit, push, open
the PR and report without waiting for it; a sweep still running is a line in the report, with its
log path. Never poll for it: a backgrounded command re-invokes the session when it exits.

The recipe excludes `tools/install-topology-selftest.sh` (run it directly when your
change is about how plugins are installed), and a killed sweep leaves `mktemp` litter that can red
the next run. The runner, the exclusion, concurrency and the scrub recipe:
[`docs/testing.md`](docs/testing.md#how-the-sweep-runs).

Every checked-in script is exercised by some selftest. CI discovers suites by glob, so a new
selftest needs no registration. CI is model-free by design (no API-billed calls).

Every shipped agent is named by a dispatcher (a skill, workflow or hook) and every schema config
key is read outside the lints, tests and docs. `scripts/check-dispatchers-and-readers.sh` enforces
it and holds its exceptions, each with a reason.

The script rule is coverage, not naming. Several scripts are covered under a differently-named
suite: `claim-issue.sh` by `claim-selftest.sh`, `check-frozen-files.sh` and
`check-configversion-migration-doc.sh` by `derive-release-selftest.sh`. Do not "fix" those by
adding a same-named suite.

The exceptions, which by design have no independent contract:
`plugins/review-toolkit/workflows/runtime-shim-lib.mjs` (named so it does not match the discovery
glob; `runtime-shim-selftest.mjs` drives it on every run), `_effective-registry.sh`,
`install-gh-bot.sh`, and the eval runners.

### Adding or changing a test

The tier map (where a new guard goes), the scenario-first rule, the no-prose-presence-guards and
no-mirror-harnesses rules and the mjs-seam grep exception live in the `writing-tests` skill, which
loads when you touch a test. Full contract, with the runtime shim and the operator-run adversarial
recipe: [`docs/testing.md`](docs/testing.md).

## Other references

- Release process: [`docs/releasing.md`](docs/releasing.md), the checklist of record.
- Consumer evaluation: [`docs/consumer-eval.md`](docs/consumer-eval.md). Releases record no
  replay; evaluation is the operator's read of consumer runs' records and verdicts, plus the
  pinned-base recipe a one-off replay uses.
- Enforcement principles: [`docs/pipeline-manifesto.md`](docs/pipeline-manifesto.md), P1–P10, the
  trust boundary and the T0 note. A judgment aid, not a gate.
