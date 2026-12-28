# Review context — second-shift

<!-- Section names must match the template exactly — see docs/extension-points.md
     "Authoring the review-context surface". -->

## Stack
- Shell-first: shipped logic is bash plus a few `.mjs` Workflow scripts driving `jq`, `gh`, `git` and the `claude` CLI; the product surface is Markdown skills and agents with JSON manifests. No package manager, no runtime service.
- Checks: `shellcheck -e SC1091,SC2015,SC2181`, `jq empty` on every JSON, `tools/run-selftests.sh`. CI is model-free: `jq` + `gh`, no API-billed calls.
- Read Claude Code's native outputs (`permission_denials`, `total_cost_usd` in `claude -p` JSON) rather than building home-grown telemetry or parsing transcripts.


## Maturity stage
- Solo maintainer on a public, user-owned repo. What is enforced and what is not: `docs/pipeline-manifesto.md` (trust boundary).
- This repo consumes itself as a smoke test.
- Changes to the harness go through the lane. A hand-made PR with no decision record is normal only for a release, a repair of `main` or a small docs edit.
- Cost is change tax (how often unrelated PRs are forced to touch a file) and consumer rounds, not line count.


## Architectural invariants & deliberate deviations
- Untouchable: review in a separate session, and never self-merge. A PR that weakens either is Critical regardless of size.
- Capability scaffolding (prose telling the model how to work, stage choreography) is meant to shrink; removing it is expected. Adjudication scaffolding (a check the build did not run, a baseline it did not write, a verdict bound to a head it cannot move) must not be weakened. Lean in a run is not lean in enforcement.
- Evidence ladder, strongest first: re-execution > reconciliation > committed record > tracker record > local record > prose claim. A local record is tamper-evident at best.
- A new mechanism (script, contract, transport, supervision layer) earns its place only by deleting a bigger one; wiring an existing tested mechanism into a new call site is fine. A new committed artifact replaces a prose claim or a weaker record, never sits beside it.
- Deliberately absent: the milestone gate and stage choreography, the mutation sweep and its registers, the committed verdict-record lane, and the config keys configVersion 3 removed (`gates`, `stageParams`, `grillWaivers`, `topology`).
- `run.sh`: the header's "Rules every line below keeps" bind every change. Every exit prints `terminal: <slug>` and wrappers route on it, so renaming a slug or moving it to another exit code is a consumer-visible break, not a refactor.
- Config reads fail closed: a present but unparseable config refuses (`env-config-unparseable`), never falls back to defaults. Zero configured checks is red unless `commands.<key>.allowUnverified` declares it.
- Anyone can comment on a public issue, so a claim marker is trusted only from the account the scheduler writes with, which is the operator's.
- The lane never releases the claimed label; the unclaim workflow does, on close.
- Release artifacts are derived at release time, every `plugins/**` change carries a `Changelog:` trailer, and a change that a user or a run would notice lands with a test (for `run.sh`, a `run*-selftest.sh` case that fails without it): `CLAUDE.md`. Wording and small helper changes need no test; do not ask for one.
- Plugin content is never vendored into consumer repos.
- What a session is told and what it may do are one contract, held in the prompts and `build_allowlist` of `run.sh`, in `lane-permission-hook.sh` and in the skill texts. For a diff that touches one of them, walk these steps through the others: a git worktree, a script in the scratch directory, one red check, an edit in `.claude/`, and a consumer ticket that changes a dependency and its lockfile. A step that the text asks for and the grants refuse, or that a new ban covers by accident, is a `[blocker]`.


## Intentional complexity
- Reviewer transport (schema-free explorer, sentinel, in-script parse, the `structured-emitter` fallback, the emit deadline) is kept on measured evidence. Do not re-propose schema-forced single dispatch; remove a mitigation only with an ablation showing it is no longer needed.
- Reviewer agent files stay even when rarely dispatched: consumers name their `.claude/second-shift/review-context/<reviewer>.md` files after them.
- `run.sh`'s slug and exit-code taxonomy and its env seams (`RUN_CLAUDE`, `RUN_GH`, `RUN_WORKTREE_ROOT`) exist for wrapper routing and fake injection in tests.
- Canary/template file pairs carry LOCKSTEP markers checked by `scripts/check-lockstep-pairs.sh`; the duplication is deliberate.
- `runtime-shim-lib.mjs` is named off the selftest discovery glob on purpose.


## Convention-required structure
- Plugin layout: `plugins/<name>/.claude-plugin/plugin.json`, `skills/<name>/SKILL.md`, `agents/*.md`.
- Selftests are discovered by the `*-selftest.sh` glob; no registration.
- Some scripts are covered under a differently-named suite (`check-frozen-files.sh` by `derive-release-selftest.sh`); do not flag a missing same-named suite.


## Naming & structure conventions
- Record and PR forms are exact strings, never paraphrased: the claim marker `<!-- stage: lean-claimed -->` (not `stage: claimed`), PR body line 1 `built-by: second-shift run <id>`, followed by ` (v<release>)`, the verdict's `reviewed-by: second-shift run <id>` line with the same suffix, the record commit subject `docs: add the decision record`.
- Slug prefixes: `usage-*` is argv, `env-*` is the environment (exit 2); exit 3 is resumable. Full table: `plugins/dev-pipeline/skills/run/SKILL.md`.
