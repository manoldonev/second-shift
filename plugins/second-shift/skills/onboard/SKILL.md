---
name: onboard
description: Onboard the current repo onto the second-shift marketplace - detects tracker/commands with provenance, drafts the configVersion 3 config for one accept-or-edit review, writes settings (following stable with auto-update, or a release pin) + config + lockfile + the consent doc (and, on request, the unclaim workflow), validates with config-lint. When asked for qa-context.md, builds or completes only that file. Run from the target consumer repo. Requires jq, gh (authenticated), git, claude.
---

You are `/second-shift:onboard`. You write the consumer repo's second-shift configuration
**from evidence, not from interview answers**. You never guess: anything provable from
git/package.json/gh is detected; anything unprovable but optional is asked ONCE in a single
batch; anything unprovable and required is a written abort.

Hard rules:
- Never copy plugin content (skills/agents/hooks) into the consumer repo. You emit config,
  a settings block, a lockfile, and the thin presence-check + its SessionStart hook (the
  sanctioned no-vendoring exception: it verifies plugin presence, it is not plugin content).
- Never ask the human to type or open a plugin-cache path.
- Never weaken a failing config-lint: fix the config until the lint is green.
- All example values you print must be the repo's real detected values; placeholders only
  where detection returned null.

## Only on request — `qa-context.md`
`.claude/second-shift/qa-context.md` tells `/review-toolkit:shakedown` how to test this repo. When
the human asks you to build or complete it, do only this section. Skip Steps 0 to 8: the config, the
settings and the lockfile stay untouched. Never offer this section yourself.

1. **Get the template.** It is the fenced block under "Authoring the qa-context surface" in
   `docs/extension-points.md`:
   `gh api "repos/manoldonev/second-shift/contents/docs/extension-points.md?ref=<ref>" --jq .content | base64 --decode`.
   `<ref>` is `.marketplace.ref` of `.claude/second-shift.lock.json`, or `main` without a lockfile.
   Use its section names and line labels exactly.
2. **Take only setup facts from the repo:** sibling repos, server addresses, and how the app starts.
   Show the file that each one came from. Never read a `.env` file.
3. **Ask for the rest.** Always ask for the organization, the recipients, the test record, the
   cleanup, and anything that reads or changes another system. Never take these from the repo: a
   cleanup found in a test teardown can delete a whole organization.
4. **Write a value that differs per person as `{env:NAME}`,** and say what to add to `.env`. A
   credential never goes in, and shakedown refuses a name shaped like a secret.
5. **Write only the sections and lines that the human confirmed,** with the file-editing tool. Leave
   out a line with no answer: no placeholder and no TODO.
   - When the file exists, add the missing sections, and the missing lines in an existing section.
     Show each addition first. Never change a line that is there.
   - The one exception is a heading that the lint rejects as unknown. Offer to rename it, and rename
     it only after a yes.
6. **Run the lint:** `bash "<installPath>/scripts/check-review-context-sections.sh" --preflight <repo-root>`.
   Find `<installPath>` with the `claude plugin list` command of Step 5 and
   `review-toolkit@second-shift`. When review-toolkit is not installed, print its install command and
   say that the lint did not run. Fix each finding that names `qa-context.md`, within the rules of
   item 5, and run the lint again. When those rules or the human's answers leave a finding, name it
   and the edit that clears it. A finding in another file is not yours to fix here: name it.
7. **Say what to do with the file.** Commit it, or exclude it from git: shakedown stops on an
   untracked file, and treats an uncommitted edit as a local stub.

## Step 0 — Preconditions
Run: `command -v jq gh git`; `gh auth status`; `git rev-parse --show-toplevel`.
Missing prerequisite → stop, print the install/login command, done.
If `.claude/second-shift.config.json` already exists: this is a RE-onboard — diff mode.
Load the existing file, run detection anyway, and present changes against the existing
values in the review screen instead of a fresh draft.
An existing `configVersion` 2 config is migrated by the same pass: the draft is the v3 shape
(Step 3), the diff guard lists the removed keys as `retired[]`, and the review screen points at
`docs/migrations/v2-to-v3.md`.

## Step 1 — Detect (provenance-first)
Run: `bash "${CLAUDE_PLUGIN_ROOT}/skills/onboard/tools/detect.sh"` and parse the JSON.
- `tracker.value == "ambiguous"` → tracker choice goes into the elicitation batch,
  presenting the evidence (origin host, MCP presence) for each option.
- `topology` is evidence only — the config has no topology. Non-empty
  `topology.siblingCandidates` means a sibling checkout (e.g. the frontend of this backend) sits
  next door: say so on the review screen and offer its own onboard at Step 8. Every checkout
  carries its own config.
- `stacks` lists what detection found (`{kind, dir, buildTool, run}`): a `jvm` entry for each Maven or
  Gradle build it drafted commands for, at any depth, then a `js` entry for each
  subdirectory `package.json` it read. `run` is the start of each command that reaches that stack
  from the repo root; the grill builds the `testRunners` entries from it. A root `package.json` has
  no entry; `packageManager` stays the JS one. The commands are already in `commands`, the JVM ones ahead of the `package.json`
  scripts and joined with `&&`, and each lane's provenance names every part, a test part, build part or script
  left out, a `pom.xml` that can build the frontend a second time, a yarn or pnpm version that a subdirectory pins, with what the `corepack` command needs or why the
  pin is not used, and any integration task not
  drafted. Show those provenance lines on the review screen. The grill's `T7.jvm-build.<key>`
  finding names each JVM build that no drafted check runs.
- `undraftedBuilds` lists each Maven or Gradle build (`{dir, buildTool, buildFile, reason}`) that
  detection found and drafted no command for. Name each one with its reason on the review screen: the
  human adds its commands, or leaves it out.
- A `js` entry with no `jvm` entry, and an empty `undraftedBuilds`: say on the review screen that
  detection found no backend build, and name the directories that the drafted checks cover. A Python
  or Go backend beside the frontend is the human's to add.
- `topology.source` names each subdirectory `package.json` that was not read, and why. Show it on
  the review screen.
- `git.baseBranch` is the remote default branch (`origin/HEAD`, falling back to `origin/main`, then
  `origin/master`), which the lane forks from and targets when the config sets no `baseBranch`.
  Detection cannot prove the repo integrates there: show it on the review screen, and when the
  repo's own docs (CLAUDE.md, CONTRIBUTING) or the human name a different integration branch,
  draft the top-level `"baseBranch": "<name>"` (provenance: that doc line or the answer). An
  existing `baseBranch` is kept, like every other existing value.

## Step 2 — Resolve the pin
Run: `bash "${CLAUDE_PLUGIN_ROOT}/skills/onboard/tools/pin-resolve.sh" manoldonev/second-shift dev-pipeline review-toolkit intake-toolkit second-shift` — add `design-toolkit` if (and only if) the design question below is answered yes.
`refSource == "tag-fallback"` → include one line in the review screen: "(pinned to tag
<ref>; this marketplace has not cut a GitHub Release yet)". Resolution failure → ABORT
with the stderr reason (likely offline or gh unauthenticated).

**Canary mode (self-consumption):** if detection's `git.originUrl` points at the
marketplace repo itself (`manoldonev/second-shift`), do NOT pin the release: use
`ref: "main"` in the settings block and the lockfile, and set every lockfile `plugins`
value to the literal `"latest"` (doctor and the thin check treat `"latest"` as
presence-only — any installed version is correct by definition, so no PR ever has to
touch the lockfile). This repo is the canary — it dogfoods every change; consumers
follow `stable` (below), never `main`. Say so on the review screen; the consent doc states the
canary exception with the Step 7 sentence.

**Updates: following is the default, a pin is the opt-out.** Outside canary mode the
recommended setup follows the `stable` tag, which every release moves to its own commit, with
`"autoUpdate": true`: each teammate's plugins update within minutes of a release, and no upgrade
PR is needed. The alternative pins the release pin-resolve found, and upgrades arrive only through
a PR that bumps it. The operator chooses in the Step 3 batch. In following mode `<ref>` is
`stable` everywhere below, and every lockfile `plugins` value is `"latest"`, as in canary mode.
When `.claude/settings.json` already holds a `second-shift` entry with `"autoUpdate": true` and a
ref that moves (`stable`, a branch, or none), keep that entry's `ref` as it stands (none: fetch at
`main` and write the lockfile without a `ref` key), do not ask, and say so on the review screen.
A release tag (`v<x.y.z>`) or a commit sha never moves, so auto-update does nothing on it: that
entry is a pin, and item 0 is asked as on any pinned repo.

## Step 3 — Draft + one-batch elicitation
Build the draft config from detection — the configVersion 3 shape, and only that:
- `configVersion: 3`
- `tracker.type` from detection (or the elicited answer). JIRA → also set
  `"writes": false` in the draft (the documented JIRA default) — reviewable on the screen.
  Say what it does on the screen: the pipeline never comments on or transitions the ticket,
  and `/dev-pipeline:run` starts its sessions without Atlassian write tools.
- `commands.<key>`, where `<key>` is the repo's name on the remote: the last part of the `origin`
  URL (detection's `git.originUrl`), after the last `/` or `:`, without `.git`. It is the same in
  every clone, whatever the clone's folder is called. With no `origin`, use the MAIN checkout's
  directory name (`git rev-parse --git-common-dir`, one level up). A sole key is read whatever it is
  called. A config with several entries is different: `/dev-pipeline:run` reads the one whose key
  equals the main checkout's directory name, so that entry needs the directory name. A RE-onboard
  keeps the keys it finds. A repo with two independently-verified surfaces (e.g. an
  npm-workspaces repo with `apps/api` + `apps/web`) is still ONE entry: root fan-out scripts
  (`yarn workspaces foreach ...`) in `lint`/`test`, or, if the surfaces need distinct verify
  commands, `lanes` (setup steps; each may carry a `cwd` under the worktree) and `extraLanes`
  (path-triggered extra checks, e.g. contract tests scoped to one workspace).
- `commands.<key>` from detection: the emitted block contains EXACTLY these keys —
  `lint`, `typecheck`, `test`, `format` from detect.sh. **Undetected
  lanes are explicit `null`** — never omit, never invent. Each non-null `lint`, `typecheck`,
  `test` and `format` is a blocking check the scheduler runs after each build, so neither `lint`
  nor `format` may rewrite files: when detect's `lint` provenance says the script runs `--fix`, or
  its `format` provenance says the script runs `--write`, flag it on the review screen and ask for
  the non-mutating command.
  (Integration/API test tiers, and `build`, are NOT config command keys — ship them via
  `extraLanes`.)
  `lanes` (setup steps) is deliberately NOT in that key list — detection cannot prove a
  repo's install command, so onboard never writes one. It is raised on the review screen
  instead (below), where the human can supply it.
- **Build tier → drafted `extraLanes` entry, not a `commands.<key>.build` key.**
  When detection's `commands.build.value` is non-null, draft one `extraLanes` entry —
  `{"name": "build", "commands": [<detected build command>], "failureClass": "TYPE_ERROR"}`
  — on the review screen with the same provenance comment style as every other drafted
  field, appended to (or starting) `commands.<key>.extraLanes`. This is a DRAFT like
  lint/test/format: the human can remove it on the accept-or-edit screen. `commands.build.value`
  being null (undetected) means no `extraLanes` entry is drafted — never fabricate a build
  command.
- **`reviewers.webComponentGlobs` when detected.** The grill below measures the repo's rendering
  surface: when its `T2.webComponentGlobs` finding names a candidate glob that matches tracked
  files, draft that glob into `reviewers.webComponentGlobs` (provenance: the grill's count) and
  re-run the grill. It is the trigger the ad hoc `/review-toolkit:review-lead` routes a11y-reviewer
  and the design-fidelity dimension on; the lane's review does not read it, and there the design
  reviewer runs on a record with design frames. The shipped default (`**/*.{tsx,jsx,vue,svelte,css,scss,less}`) is repo-wide, so
  the finding fires only on a surface it does not list, such as an Angular `.html` + `.ts` tree.
  A repo with no rendering surface gets no key.
- **`commands.<key>.testRunners` when detected.** The grill gives one finding for each runner it can
  propose: `T6.testRunners.<key>` for the root `package.json`, `T6.testRunners.<key>.jvm[.<dir>]` for
  a Maven or Gradle build, `T6.testRunners.<key>.js.<dir>` for a subdirectory frontend. Draft the
  `value` of every one that carries it as an entry of `commands.<key>.testRunners`, in the order of
  the findings and in one pass (provenance: each finding's evidence), then re-run the grill. Once one
  entry is set, the grill proposes no other, so an entry left out of this pass is lost. These are the
  runners the fails-without-the-change check needs; without them every run reports that check
  not-applicable. The human can remove an entry on the accept-or-edit screen. A finding with no
  `value` drafts nothing. Its proposal says why: the `when` globs have to come from the human, or
  some test files of the repo have no runner, and a tagged one would be red on every run.
- **When detection returned no command lanes at all** (every one `null` — the normal
  outcome for a stack `detect.sh` does not cover: Python/pip/poetry/uv, bun, cargo, go),
  say so plainly on the review screen rather than presenting the empty table as done:
  a run with no configured check (and no `## Checks` in its intake record) ends red on its
  checks. Offer the two honest exits — fill in the repo's real commands now, or set
  `commands.<key>.allowUnverified: true` to declare the zero-check opt-out deliberately.
- **Say on the review screen that the lane writes as the operator:** its claim, commits, comments
  and PR go through the operator's own `gh` and git login.
Ask AT MOST one AskUserQuestion batch, containing ONLY (skip any that detection settled):
  0. updates (skip when an existing entry already follows with auto-update, Step 2): **follow
     `stable` with auto-update** (recommended: releases arrive on their own, nobody runs behind)
     or **pin `<the resolved release>`** (nothing changes until a PR bumps the pin; installs are
     user scope, so the pin holds per machine, and another repo pinned to a different release
     on the same machine conflicts with it)
     On a RE-onboard of a pinned repo, ask it too and recommend the switch strongly: the question
     text names the current pin, says its teammates stay on that release until someone opens an
     upgrade PR, and keeping the pin is the second option, never the default.
  1. tracker (only if ambiguous — show evidence per option)
  2. branch prefix, two-part. **(a)** the team's `tracker.branchPrefix`, committed (recommended:
     `claude/<repo>-` for github, with the repo name of `commands.<key>` above; a team prefix for
     jira too, since the config is shared; a RE-onboard keeps the prefix it finds). **(b)** the
     operator's OWN prefix for their runs — ALWAYS ask, even when (a) was settled by detection: propose `<login>/` (from `gh api user --jq .login`, else the local part
     of `git config user.email`) as the recommended option, with "keep the team's prefix" as the
     other. It is written to the gitignored `.claude/second-shift.config.local.json`, never to the
     committed config (docs/config-schema.md#per-engineer-override).
  3. design fidelity, two-part — **what it buys: review gains a design-fidelity dimension, and
     with `liveRender` every declared route is rendered after each build and smoke-checked for
     the value it must show — and, with `{textScale}`, for text that overflows or clips at 2×
     text size — instead of a reviewer's opinion of a diff** (docs/extending.md
     §3.5; docs/live-render.md).
     (only if detection saw a UI-shaped repo — sibling FE candidate,
     or framework deps like react/vue/svelte in the root package.json or in the package.json of a
     `js` stack's directory — or a design MCP in
     `claude mcp list`): include design-toolkit? If yes, WHICH provider — emit top-level
     `design: { "provider": "figma" }` or `{ "provider": "claude-design" }`.
     Declined or not UI-shaped → NO `design` key at all (absent = no provider, which
     means the figma family: the ad hoc review-lead still routes figma-faithful-reviewer on
     web-component diffs).
     When design is accepted, also detect a render harness: a `render:verify` script in
     this repo's package.json (or a script whose usage names `--route`/`--out`). Detected →
     offer `design.liveRender` pre-filled (`command: "yarn render:verify --route {route} --state {state} --out {out}"`);
     the command runs in the ticket worktree, so a harness in a subdirectory carries its own
     `cd`. Ask for `smokeCommand` (`{route}` and `{mustShow}` placeholders; it must exit
     non-zero unless the route shows that data-test id or copy string) — detection cannot prove
     one, and a record that declares a must-show value with no `smokeCommand` stops the run.
     In the same question offer the optional `{textScale}` placeholder (unquoted, e.g.
     `--text-scale {textScale}`): the scheduler then runs the smoke at `1` and at `2`, and the
     command takes on a second duty — at each scale, scale the text only (root font-size, not
     page zoom) and exit non-zero when any text overflows or is clipped. Without it the smoke
     runs at 1× and every run notes `scaled smoke: not configured`. The
     operator may add `readyProbe`, and may drop `{state}` if the harness cannot drive one.
     In the same question ask which servers the render needs that the harness does not boot
     (a sibling backend, say). Each one the operator names becomes a `servers` entry: `name`,
     `start` (takes `{port}`, and `{envFile}` when it reads one; it runs in the ticket
     worktree, so it reaches a sibling checkout through the main checkout, as
     docs/live-render.md shows, never through `../`), `port` (one fixed port, the one the
     harness calls), `readyUrl` (takes `{port}`), and
     optional `envFile` and `envTemplate`, both relative to the main checkout. On a ticket with
     design frames `/dev-pipeline:run` starts each one before the first build and stops it at
     every exit. A service left out of `servers` is the operator's to start; `readyProbe` only
     probes it (docs/live-render.md).
     In the same question ask whether the frontend needs a login, and where the harness keeps
     its Playwright storage-state file. That path becomes `storageState`: absolute, or relative
     to the main checkout. The review's headless browser loads that stored login; the run
     never creates or refreshes it (docs/live-render.md).
     Undetected or declined → omit the `liveRender` key (a ticket whose record declares design
     frames then has nothing to render with; docs/live-render.md).
  4. reviewer deltas — **what they buy: `add` puts a reviewer that knows this repo's domain on
     every panel of the ad hoc `/review-toolkit:review-lead`; `remove` stops a shipped reviewer
     whose findings you always dismiss from spending a slot there** (docs/extending.md §3.3).
     (`reviewers.add` for repo-local reviewer agents, `.remove` for shipped
     reviewers that don't fit — e.g. db-reviewer in an FE repo —, `.modelOverrides`, `.tierMap`).
     Say on the screen that the lane's review is one session: it reviews the diff itself, reads
     `review-context.md` (question 6), and dispatches no reviewer except a design-fidelity
     reviewer on a record with design frames. These deltas shape only the ad hoc review.
     Recommended default: none. Emit the reviewer deltas ONLY when the answer is non-empty
     (`reviewers.webComponentGlobs`, drafted above, is independent of this answer).
  5. **github tracker only — the first-run wall, absorbed here:**
     "Create the lane's eight labels now?" On yes, print AND run:
     `gh label create ready-for-dev`, `in-progress`, `epic`, `needs-spec-work`,
     `needs-plan-review`, `needs-intake-review`, `opus`, `sonnet` (skip ones that already
     exist). The first six are the defaults of `tracker.labels.queue`,
     `tracker.labels.claimed` and `tracker.labels.blockers`; a repo that sets those keys
     creates its own names instead. `opus` and `sonnet` are the sizing labels intake applies
     and the scheduler reads for the build model: launched with neither and no
     `--build-model`, the scheduler stops before its first round.
  6. **`review-context.md` scaffold (accept-or-edit, never mandatory; default "later").**
     Offer to scaffold a starter `.claude/second-shift/review-context.md` so reviewers key on
     named sections instead of inferring from the diff. **What it buys: the lane's review
     session reads it, and every reviewer of the ad hoc review-lead self-loads it, so stack, severity calibration and known-accepted patterns are stated once
     instead of re-inferred — and re-argued — on every review** (docs/extension-points.md,
     "Authoring the review-context surface"). **The offer default is "later"** —
     onboarding stays green without it. Hard rules if accepted:
     - Emit **only sections whose content the human confirmed in this batch** — never a
       TODO-bodied heading: a present-but-hollow section is a fake policy reviewers quote back.
     - **Never scaffold `## Maturity stage` with example text** — a maturity declaration is a
       severity waiver; write it only from the human's real posture, else omit it.
     - `detect.sh` detects tracker/topology/pkg-manager/lanes and JVM build tools — **not**
       frameworks/ORM — so every
       section body is elicited, not auto-filled; a value you can only guess goes in as a
       pointer line, not a fabricated fact.
     Section names + readers come from the catalog (`docs/extension-points.md` "Authoring the
     review-context surface"). To write it, pipe confirmed H2 blocks to
     `bash "<installPath>/skills/onboard/tools/scaffold-review-context.sh" <repo-root> --title "<repo>"`,
     then run `check-review-context-sections.sh --preflight <repo-root>` to confirm it is clean.
  7. **The unclaim workflow (github tracker only; ONE offer):** "Emit the consumer-repo unclaim
     workflow — on issue close, release the pipeline's claimed and queue labels, which nothing
     else does?" Recommended: yes for a repo that runs GitHub Actions. **What it buys: a closed
     issue releases its labels without anyone remembering to** (docs/team-rollout.md). Say that
     it **writes**, holding `issues: write` to remove two labels from one closing issue. Its own
     `permissions:` block grants that, so no repo setting has to change. On no / a non-Actions repo /
     a non-github tracker, emit nothing (absent = off). There is no other consumer CI workflow
     to offer: the lane's verdict is a PR comment, not a committed record a CI job could check.
Then present the **complete draft as one accept-or-edit screen**: a JSONC block where every
line carries a provenance comment, e.g.
    "lint": "yarn lint",          // from package.json scripts.lint
    "test": null,                 // no scripts.test in package.json — pipeline will skip this lane
    // "lanes": [{"name": "install", "commands": ["npm ci"]}],
    //                            ^ setup steps, run before every verify. A pipeline worktree
    //                              is a FRESH checkout with no node_modules/.venv (gitignored),
    //                              so add this if your verify lanes need installed deps.
    //                              Undetectable — supply it here or leave it out.
Render that `lanes` line with the install command of the package manager detection actually
found — `yarn install --immutable` for yarn, `pnpm install --frozen-lockfile` for pnpm, `npm ci`
for npm — rather than the `npm ci` literal above; showing a pnpm adopter an npm command is a
wrong-but-plausible suggestion. That root entry is shown only when a root `package.json` exists.
For each `js` stack show one entry of its own, with `cwd` set to its `dir` and the install command
of its `buildTool`, for example
`{"name": "install-frontend", "cwd": "frontend", "commands": ["npm ci"]}`. When that directory has
no lockfile the command is `npm install`, because `npm ci` needs one.
When `packageManager` is null, omit the example command; when
`stacks` is empty too (a stack detection does not cover), point at the onboarding guide instead of
guessing one.
The `lanes` line is review-screen guidance only: it is shown commented, and Step 4 emits the
accepted config as pure JSON, so a stub the human does not fill in is simply absent from the
file (`config-lint` runs `jq empty` and would reject a comment).

**Before you render the screen, GRILL the draft.** Write the draft config (pure JSON, comments
stripped — the same document Step 4 would emit) to a temp file, then run
`bash "${CLAUDE_PLUGIN_ROOT}/skills/onboard/tools/config-grill.sh" <repo-root> "$TMPDIR/second-shift-draft.json"`
and parse its JSON. It reports what `config-lint` structurally cannot: a capability that is
detectably OFF. Absence is legal for every optional key, so the lint never looks at the tree,
and nothing downstream looks either — a capability that is off simply never runs and the run
still reports green.

- Every entry in `findings[]` renders as a **warning line** at the top of the accept-or-edit
  screen: the finding's `evidence`, then its `proposal` verbatim. The proposal names the
  benefit; do not paraphrase it down to a key name, which motivates nobody.
- Findings are **advisory**: the human adopts the proposal or accepts the screen with the
  finding standing. There is no waiver key — declining is a choice made on this screen, and
  doctor keeps reporting the finding as a WARN.
- Every entry in `notEvaluated[]` renders as an informational line. It has no proposal.
- The checker **re-runs on each loop iteration**, so an adopted proposal visibly clears.

**On a RE-onboard, also DIFF the draft against the existing config.** Same temp file, one more
call:
`bash "${CLAUDE_PLUGIN_ROOT}/skills/onboard/tools/config-diff-guard.sh" .claude/second-shift.config.json "$TMPDIR/second-shift-draft.json"`
— and parse its JSON. On a FRESH onboard there is nothing to diff; skip it. The guard protects
every existing non-null value, because there is no discriminator for "human-authored": detection
emits nothing at all for the keys the audited regression destroyed, and for keys it does produce,
an existing value is indistinguishable from a prior run's detected one.

- Every entry in `deltas[]` renders as a **blocking line** alongside the grill's findings, with
  the entry's `evidence` then its `proposal` verbatim.
- Every entry in `unmatchedAcks[]` renders informationally and never blocks — it means an
  acknowledgment named a path no delta carries, so nothing was dispositioned.
- Every entry in `retired[]` renders informationally and never blocks: a leaf under a key
  configVersion 3 removed, which the draft cannot carry (`docs/migrations/v2-to-v3.md`). The
  one key that MOVED, `stageParams.webComponentGlobs`, is compared at
  `reviewers.webComponentGlobs` instead, so dropping its value is still a delta.
- The guard **re-runs on each loop iteration**, and "no unacknowledged deltas" is the accept
  predicate.
- A delta is cleared by fixing the draft, or — when the human confirms the removal or a genuine
  re-detection — by re-running with `--ack <path>` for that one path. Acks are exact, per-run, and
  write nothing. **Never `--ack` a path the human has not confirmed**: the flag is typed by you,
  and it is the only thing standing between a silent destruction and a seen one.
- **Exit 3 stops the onboard; it is never a skip.** Proceeding would write a draft over a config
  nothing compared it against. Exit 3 covers every usage and IO error, so read the **message** and
  never key the remedy off the code alone: only `not a single JSON object` names the config itself
  — most often one damaged into two documents by a doubled write or a botched conflict resolution
  — and only that one is the human's to repair. Every other shape (a missing file, a malformed
  invocation, a `--ack` with no value, a comparison that could not run) is this call being wrong,
  and is yours to fix and re-run. **Never propose replacing a config on an exit 3 whose message
  did not name it**: that would be this guard causing the destruction it exists to prevent.

This adds **no question batch and no new surface**. Disposition is captured by the human
editing the screen they are already editing — fixing the key, adopting a proposal, or
confirming the removal — so the "at most one AskUserQuestion batch" rule above and the "not a
wizard" framing below both stand unamended.

The human accepts or edits values; loop the screen until accepted. This is a diff review
of a 90%-correct document, not a wizard.

## Step 4 — Emit `.claude/second-shift.config.json`
Write the accepted config as PURE JSON (comments stripped) with a `$schema` first key:
    "$schema": "https://raw.githubusercontent.com/manoldonev/second-shift/<ref>/schema/second-shift.config.schema.json"
(<ref> = the pinned ref from Step 2, or the followed ref in following mode, `main` when that entry has none — live editor validation forever, at the right version.)

Then `.gitignore` and the per-engineer file, from Step 3 item 2(b):
1. Add each of these two lines to `.gitignore` when `git check-ignore` says that its path is not
   ignored yet. Only append, never change a line that is there. `.gitignore` is committed with the
   onboarding PR, so both stay out of git for every teammate.
   - `.claude/second-shift.config.local.json`, each engineer's own prefix.
   - `.claude/pipeline-state/`, the working files of intake and the run. Ask with the trailing
     slash: `git check-ignore -q .claude/pipeline-state/`.
2. When the operator chose their own prefix, write `.claude/second-shift.config.local.json` as
   `{ "tracker": { "branchPrefix": "<their prefix>" } }`. When they kept the team's,
   write `{}`, which silences the session-start reminder. The file may hold nothing but the
   prefix: run.sh refuses any other key (`env-config-local`).

## Step 5 — Validate in a loop
Resolve config-lint and the tier alphabet it reads (review-toolkit's `model-tiering.md`) from the
same list, taking the record that loads in this repo — its project-scope record when one exists,
else the newest user- or local-scope one, never another repo's:
`claude plugin list --json | jq -r --arg id <id> --arg root "$(git rev-parse --show-toplevel)" '[.[] | select(.id==$id and ((.projectPath // "") == $root or .scope=="user" or .scope=="local"))] | ((map(select(.scope=="project" and ((.projectPath // "") == $root))) | sort_by(.lastUpdated // "") | last) // (sort_by(.lastUpdated // "") | last)) | .installPath // empty'`
with `dev-pipeline@second-shift`, then `review-toolkit@second-shift`.
- Found → `SECOND_SHIFT_TIER_DOC="<review-toolkit installPath>/model-tiering.md" bash "<dev-pipeline installPath>/tools/config-lint.sh" .claude/second-shift.config.json`
  (review-toolkit not installed → fetch its `model-tiering.md` as below and point the variable at it.)
- Not installed yet (normal on first onboard) → fetch the SAME files at `<ref>`:
  `gh api "repos/manoldonev/second-shift/contents/plugins/dev-pipeline/tools/config-lint.sh?ref=<ref>" --jq .content | base64 --decode > "$TMPDIR/config-lint.sh"`
  and `gh api "repos/manoldonev/second-shift/contents/plugins/review-toolkit/model-tiering.md?ref=<ref>" --jq .content | base64 --decode > "$TMPDIR/model-tiering.md"`,
  then run `SECOND_SHIFT_TIER_DOC="$TMPDIR/model-tiering.md" bash "$TMPDIR/config-lint.sh" .claude/second-shift.config.json`.
  Without the alphabet a tier-named `reviewers.modelOverrides` value is rejected ("cannot read
  the tier alphabet").
  (Any ref onboard can resolve is ≥ v2.1.0 — the first release that ships onboard also ships
  the `$schema`-aware config-lint, so the fetched lint always accepts the emitted config.)
Non-zero → fix the config (asking the human only if the fix needs a decision), re-run.
Loop until `config-lint: OK`.

## Step 6 — Settings: the marketplace entry, no plugin list
Target state in `.claude/settings.json` (MERGE — never clobber unrelated keys):
    "extraKnownMarketplaces": { "second-shift": { "source": { "source": "github", "repo": "manoldonev/second-shift", "ref": "<ref>" } } }
The committed settings never list the plugins: a `true` entry under `enabledPlugins` whose key
ends in `@second-shift` steers each collaborator to a project-scope install, and second-shift
installs at user scope instead (Step 8). On a RE-onboard, remove those `true`
entries and say so on the review screen; keep a `false` entry, which is the repo's opt-out.
The lockfile, not the settings, names the plugins each machine installs.
In following mode the entry carries `"autoUpdate": true` beside `"source"`, and an existing
following entry is kept unchanged.
Mechanics: read the existing file (or start from `{}`), apply
    jq --arg ref "<ref>" '.extraKnownMarketplaces = ((.extraKnownMarketplaces // {}) + {...}) | if .enabledPlugins then .enabledPlugins |= with_entries(select(((.key | endswith("@second-shift")) and .value == true) | not)) | (if .enabledPlugins == {} then del(.enabledPlugins) else . end) else . end'
and WRITE the result back with the file-editing tool. If the write is blocked or denied:
write the full merged document to `.claude/settings.json.second-shift-proposed` instead and
print: "Live settings write was blocked. Review and apply:
`mv .claude/settings.json.second-shift-proposed .claude/settings.json` (or merge by hand if
you had local content), then restart the session."
(Installing a plugin via the CLI never writes the marketplace pin, so this settings block is
what puts teammates on `<ref>`; it is load-bearing, not convenience.)

## Step 7 — Emit `.claude/second-shift.lock.json`
Exactly this shape (the contract /second-shift:doctor and the SessionStart presence check read):
    { "marketplace": { "name": "second-shift", "repo": "manoldonev/second-shift", "ref": "<ref>" },
      "plugins": { "<name>": "<version>", ... },
      "generatedBy": "second-shift:onboard@<this plugin's version>" }
In following mode every `plugins` value is `"latest"`. Pinned: `plugins` = the pin-resolve `plugins` map verbatim — exact plugin.json versions AT the
pinned ref, never local cache values. `design-toolkit` appears only when accepted.

Also emit the thin check (presence-verification, the sanctioned no-vendoring exception):
1. Copy `${CLAUDE_PLUGIN_ROOT}/templates/consumer/second-shift-doctor.sh` to
   `.claude/tools/second-shift-doctor.sh` (create the dir; keep the executable bit).
2. Merge into `.claude/settings.json` (same merge mechanics + .proposed fallback as Step 6):
       "hooks": { "SessionStart": [ { "hooks": [ { "type": "command",
         "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/tools/second-shift-doctor.sh\"",
         "timeout": 10 } ] } ] }
   MERGE rule: if a SessionStart array already exists, APPEND the entry — never replace.
3. Tell the human these two files get committed with the config + lockfile.

Also emit the consent doc:
1. Copy `${CLAUDE_PLUGIN_ROOT}/templates/consumer/SECOND-SHIFT.md` to `.claude/SECOND-SHIFT.md`,
   substituting `{{REF}}` with `<ref>` (`main` when a following entry has none) and `{{PLUGIN_LIST}}` with the comma-separated
   backticked names of the enabled plugins from the lockfile's `plugins` map — names only,
   never versions: the lockfile owns those, and a rendered copy drifts on every release.
   Strip the design-toolkit section when design-toolkit was not accepted.
   In following mode, add this sentence after the first paragraph: "Plugins update on their
   own: this repo follows `<ref>` with auto-update, so each release reaches you within minutes,
   and `/reload-plugins` applies it to a running session."
   In canary mode, add this sentence there instead: "This repo is the second-shift marketplace
   itself: it takes every plugin from `main` to try each change before it is released, while
   other repos follow `stable` or pin a release."
2. If the repo has a `CLAUDE.md`, offer (in the SAME final message — never a new interview,
   never silently): append `- Toolkit consent + inventory: .claude/SECOND-SHIFT.md` to it.

Also emit the unclaim workflow — **only when accepted in Step 3 item 7** (skip this block
otherwise; it is opt-in, not part of the default emitted set): copy
`${CLAUDE_PLUGIN_ROOT}/templates/consumer/second-shift-unclaim.sh` to
`.claude/tools/second-shift-unclaim.sh` (keep the executable bit) and
`${CLAUDE_PLUGIN_ROOT}/templates/consumer/second-shift-unclaim.yml` to
`.github/workflows/second-shift-unclaim.yml`. **Verbatim**: the script resolves
`.tracker.labels.claimed` and `.tracker.labels.queue` from the committed config at run time, so
a name substituted at install would only be a rendered copy that drifts. Tell the human it holds
`issues: write` and removes those two run-state labels from one closing issue (never `blockers`,
which holds permanent classifications like `epic`), and that nothing else releases them: the
labels go stale when the item CLOSES, and no lane session is guaranteed to be running at that
moment — a hand-closed item never had one. Also say that the workflow's `permissions:` block gives
its token exactly the access that it names, also when the repo's default workflow permission is
read-only, so no repo setting has to change.

Then check the format of what this run wrote. A repo whose CI runs a format check fails the
onboarding PR on files onboard wrote unformatted.
1. Run the `format` command. When it passes, format nothing: it may not read these files at all.
2. When it names files that this run wrote or changed, run its formatter in write mode on those
   files and on nothing else. Never run a write-mode script over the whole repo. For prettier, the
   command follows the lockfile beside the `package.json` that installs prettier:
   - `package-lock.json`, or no lockfile: `npx --no-install prettier --write <files>`
   - `yarn.lock`: `yarn prettier --write <files>`
   - `pnpm-lock.yaml`: `pnpm exec prettier --write <files>`

   When prettier is installed only in a subdirectory, run the same command there, with absolute
   file paths: `(cd <dir> && npx --no-install prettier --write <absolute paths>)`.
3. After a write, run the `format` command again. Report a result that is still red in the final
   message.

With no `format` command, or a red one whose tool takes no file list, write nothing and say in the
final message which files to format before committing.

A RE-onboard whose repo still carries `.github/workflows/second-shift-ci.yml`,
`.claude/tools/second-shift-ci-check.sh` or `second-shift-delta-guard.*` flags them on the
review screen for deletion: they read a verdict record the lane no longer writes
(`/second-shift:doctor` FAILs on them too).

## Step 8 — Verify and hand off
1. Run `claude plugin list` and `claude plugin marketplace list --json`, and check the
   second-shift marketplace registration: if a USER-scope registration of `second-shift`
   exists WITHOUT a ref while the project pins one (jq: `.[] | select(.name=="second-shift")
   | .ref // empty` is empty for that entry), warn:
   "Your user-level marketplace registration is ref-less and shadows the project pin ON
   THIS MACHINE ONLY — teammates are protected by the project ref. `/second-shift:doctor`
   tracks this." In following mode, check the registration's ref against `<ref>` instead: on a
   release tag or a sha, print `claude plugin marketplace add manoldonev/second-shift@<ref>`
   (in-place replace) and "then turn on its auto-update: `/plugin` → Marketplaces →
   second-shift", because a frozen registration never updates; on another moving ref, say the
   plugins here update from that ref instead.
2. Print the install commands, at user scope, for whatever the bundle needs that
   `claude plugin list --json` shows as not installed at this project: first
   `claude plugin marketplace add manoldonev/second-shift@<ref>` when the marketplace is not
   registered (`manoldonev/second-shift` when a following entry has no ref), and in following
   mode "then turn on its auto-update: `/plugin` → Marketplaces → second-shift", because a
   registration the CLI adds carries no `autoUpdate`; then
   `claude plugin install <p>@second-shift` (one per missing plugin, except one that another
   printed line brings in). Never `--scope project`.
   A `dev-pipeline` install line brings in `review-toolkit` and `intake-toolkit`. An
   `intake-toolkit` install line brings in `review-toolkit`. For each missing plugin that you leave
   out for this reason, print `<p>: installed with <the plugin that brings it in>`. When
   `dev-pipeline` is already installed and a toolkit is missing, that toolkit keeps its own line.
   First run `bash "${CLAUDE_PLUGIN_ROOT}/skills/doctor/tools/scope-shadows.sh"` — for any
   plugin it reports `user-served` or `shadowed`, print
   `<p>: served at user scope (<version>) — already installed` **instead of** that
   plugin's install line. Say it rather than skipping
   silently: a silent skip is indistinguishable from "nothing was missing".

   The same run reports `other-marketplace<TAB>second-shift<TAB><marketplace><TAB><scope>` for
   each `second-shift` record installed from another marketplace, such as the plugin directory's
   `second-shift@claude-plugins-official`. When it reports one:
   - If `second-shift@second-shift` is missing, its user-scope install line comes first.
   - After the `second-shift` line (its install, or its "served at user scope" line), print one
     `claude plugin uninstall second-shift@<marketplace> --scope <scope>` per row, saying why:
     the marketplace copy is the one the lockfile pins, and the other copy updates outside that
     pin. On a `project`-scope row, add that the uninstall also edits the committed
     `.claude/settings.json`, so review `git diff -- .claude/settings.json` before committing.
3. Print the paste-ready CONTRIBUTING snippet below, word for word: it is the same text in every
   repo, so fill in nothing. `<repo>`, `<ref>` and `<plugin>` stay as they are, because the
   teammate's session reads them from the lockfile. Print it inside a fence of five backticks, as
   here, so that the inner fence survives the copy:

   `````markdown
   ## second-shift toolkit

   This repo uses the second-shift plugins. Read `.claude/SECOND-SHIFT.md` first: it says what installs
   and which hooks run. Then open Claude Code in this repo, trust the folder, and paste this message:

   ```text
   Set up this machine for the second-shift plugins that this repo uses.

   1. Read .claude/SECOND-SHIFT.md. Tell me in a few lines what installs and which hooks run. Install nothing yet.
   2. Compare .claude/second-shift.lock.json with `claude plugin list --json` and `claude plugin marketplace list --json`. Show me the commands that this machine needs:
      - If the second-shift marketplace is not registered: `claude plugin marketplace add <repo>@<ref>`, with the repo and the ref from the lockfile. Leave out `@<ref>` only when the lockfile has no ref.
      - For each plugin in the lockfile that is not installed as `<plugin>@second-shift`, at user scope or for this repo: `claude plugin install <plugin>@second-shift`. Never add `--scope project`.
      - No command for a plugin that another command in your list brings in. Installing `dev-pipeline` also installs `review-toolkit` and `intake-toolkit`. Installing `intake-toolkit` also installs `review-toolkit`. Tell me which plugins come in this way.
      - No command for a plugin that .claude/settings.json, .claude/settings.local.json or my user settings turn off.
      - No command for a plugin that is installed at another version. Tell me about the difference. `latest` in the lockfile means that any installed version is fine.
      - No command for a marketplace that is registered at another ref, or with no ref when the lockfile has one. Tell me that these installs come from that ref and not from the repo's.
   3. Wait for my yes. Then run the commands. Then read `claude plugin list --json` once more: an older release does not bring in the other plugins. My yes also covers `claude plugin install <plugin>@second-shift` for each lockfile plugin that is still not installed. Still run no command for a plugin that the settings turn off or that is installed at another version.
   4. Tell me what is left: restart Claude Code, then run /second-shift:doctor and fix what it reports.
   ```
   `````

   When `CONTRIBUTING.md` at the root, in `.github/` or in `docs/` already has a
   `## second-shift toolkit` section, name that file and tell the human to replace the section with
   this snippet. Never write the file yourself.
4. State the restart verdict plainly: "Restart this Claude Code session after installing
   plugins — component registration happens at session start." Then say: "After the restart, run
   `/second-shift:doctor`. It names each plugin that is still missing, with its install command."
5. **Print the first-run path — the onboarding finish line.** Print, in order, as post-restart
   steps:
   1. Merge the onboarding PR first: a run cuts its worktree from the remote default branch,
      so its sessions read the plugin settings from there.
   2. `/intake-toolkit:intake <ticket>` on a small ticket with no external-infrastructure ACs —
      it puts the open decisions to the human and writes the intake record the lane commits as
      the branch's first commit. On the github tracker it also sizes the ticket with `opus` or
      `sonnet`, the label the scheduler reads for the build model; it does not queue a ticket it
      did not split.
   3. On the github tracker, the human queues it: `gh issue edit <ticket> --add-label
      ready-for-dev` (without it the scheduler exits 3, `not-queued`). Under jira there is no
      label: `/dev-pipeline:run` sizes the ticket at launch and records that it did.
   4. `/dev-pipeline:run <ticket>` — it checks the config, the record, the lane's commands and
      the design declaration before it claims anything.

   `tracker.branchPrefix` is already set, and the labels were handled in Step 3 for the
   github tracker.
6. Remind: commit `.claude/settings.json`, `.claude/second-shift.config.json`,
   `.claude/second-shift.lock.json`, `.claude/tools/second-shift-doctor.sh`, and
   `.claude/SECOND-SHIFT.md` in one PR — **plus**, when the unclaim workflow was accepted at
   Step 3 item 7, `.github/workflows/second-shift-unclaim.yml` +
   `.claude/tools/second-shift-unclaim.sh` in the same PR, and the `.gitignore` lines Step 4
   added (`.claude/second-shift.config.local.json` and `.claude/pipeline-state/`).
   Never commit `.claude/second-shift.config.local.json` itself: it is the operator's own. Tell
   them teammates get a session-start reminder to create theirs.
7. **Sibling candidates → offer the sibling's own onboard.** When detection reported
   `topology.siblingCandidates`, print: "The sibling repo needs its own onboard for
   `/dev-pipeline:run`: `cd <sibling path>`, then run `/second-shift:onboard` there. Each checkout
   carries its own config, keyed by its own repo's name, and a ticket runs from the checkout
   of the repo it belongs to — the lane routes by the directory it is launched in." Offer to `cd`
   and re-invoke onboard on the sibling now if the session can reach that path; otherwise leave
   it as the next step.
