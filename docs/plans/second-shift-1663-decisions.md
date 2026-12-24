# Decision record — #1663 Intake saves the screens of a design artifact, and the design skills read the saved copy

Receipt: v6

## Summary

Intake reads a Design artifact on claude.ai and saves the ticket's screens on the operator's machine. The receipt names the source, the version and the hash of each file. The receipt lint checks those lines. The design skills read the saved copy, and the code for the closed `DesignSync` tool goes. The scheduler and the review follow in #1664.

Open regions: OR-2, images uploaded to the design are named and not saved.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or a tool, with its proof. `ticket-sourced` = the operator decided in a linked ticket comment.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Who reads the design | Intake reads the design artifact and saves the ticket's screens. The build and the review read the saved copy and never claude.ai. A later edit of the design does not change a planned ticket. | user-answered | intent |
| D-2 | Where the saved copy lives | In `.claude/pipeline-state/<issue>-design/` of the main checkout, on the machine that ran intake. It is never committed. The committed record holds only the artifact link, the version and the hash of each file. The operator was asked where the saved copy of a design is kept, with both options, and answered: "Only on that machine" (2026-12-24). | user-answered | intent |
| D-3 | The provider rule for a Claude Design link | `design-faithful-spec` is skipped only when `design.provider` is `figma`. The link then takes the rough-input route and travels beside the input. A repo with no provider keeps today's behavior (D-20). https://github.com/manoldonev/second-shift/issues/1276#issuecomment-6903575852 | ticket-sourced | intent |
| D-4 | Which link is a design | A `claude.ai/artifact/<id>` or `claude.ai/code/artifact/<id>` link whose file list holds `project/canvas.json` with a `boards` map. An artifact whose files show no canvas is an ordinary link, and intake asks nothing. When the link cannot be checked, intake on a `claude-design` repo asks whether it is the ticket's design. For an old `claude.ai/design/...` link, intake says that it cannot be read and asks for the artifact link. | user-delegated | intent |
| D-5 | The tool facts | `list_files` gives the version, and a path, size and sha256 per file. `read_file` with `paths` saves whole files to disk, at most 32 paths and 4 MiB per call. Both serve an artifact made from a type only to its owner, by the tools' own descriptions. A saved file is byte-exact. run: `shasum -a 256 project/canvas.json` → for the copy that `read_file` saved from a real design, equal to the sha256 that `list_files` gave. | codebase-derived | fact |
| D-6 | How the operator picks the screens | Intake reads `canvas.json` and lists the boards by page, with title and size. It recommends the boards that match the ticket, and the operator answers. A `#artboard-<name>` or `#page-<id>` part that names a board or a page preselects it. Any other fragment is ignored. | user-delegated | intent |
| D-7 | What is saved | The chosen screens, and each `project/` file that they load, also through another loaded file: `dc-import` components, stylesheets, scripts and images. An `<a href>` to another screen is navigation and loads nothing. Also `project/canvas.json`, and the `tokens.json` and CSS files of each `project/ds/<name>/`. Files marked `of_type` are not saved. | user-delegated | intent |
| D-8 | Who holds the procedure, and when files reach the state directory | `design-faithful-spec` holds the read-and-save procedure. It saves into the session scratchpad. The Receipt stage copies the files to the final place and compares each hash again. A second intake replaces the whole directory. On a split, each slice gets its own copy of its screens. | user-delegated | intent |
| D-9 | The record lines | In `## Design frames`. Inputs: the line `Design source: <artifact link> version <version>` (required, once), the five-cell RS rows with the saved file's path as the frame cell (required), one line ``- `<path>` sha256 <64 hex>`` per saved file (required). Outputs: lint exit 0, and the frame count on stdout as today. Errors: lint exit 1 with one named violation for each case of AC-6. Under `claude-design`, each bullet of the section must be a well-formed saved-file line. A path starts with `project/` and holds no `..`. | user-delegated | intent |
| D-10 | When the lint applies the new rules | On a receipt from disk, only on `design.provider: "claude-design"` with frames rows, on every receipt version. No new receipt version. An older receipt whose frame cell is a bare name is refused. The new rules, those of D-11 included, do not apply to a record that a branch already carries: the scheduler lints it at each pushed head with `LEDGER_LINT_REPO_ROOT` set, and reads the frames from the first commit. Changed in build: a committed record that passed before would go red at its next head, and an unattended build cannot save a screen to fix it. | user-delegated | intent |
| D-11 | The lint under other providers | Under `figma`, a `Design source:` line or a bullet with a `project/` path and `sha256` in the design section is a violation. Other bullets pass. With no provider, the lint checks neither. | user-delegated | intent |
| D-12 | A design that cannot be read | Intake names the reason from AC-7 and asks for a design that it can read. A design of a colleague is such a case: the operator makes a copy that they own. When the operator chooses to continue without it, the record says `Design: none — the design could not be read: <reason>`. `receipt.md` allows that form for this case. | user-delegated | intent |
| D-13 | The contract library | Delete `lib/` with its `design-lib-selftest.sh`, `tools/`, `fixtures/` and `README.md` of `design-faithful`. Delete the worked example of `design-faithful-spec` and its link, because its fixture goes. The session reads the screen's HTML itself. The library parses the old bundle: `styles.css` and `screens/*.jsx`. run: `git grep -ln "design-faithful/lib" origin/main -- plugins scripts tools` → the spec skill's text, a comment in the library's own `emit.test.mjs`, the archeology baseline and a comment in `run-selftests.sh`. | user-delegated | intent |
| D-14 | The push of a design system | Delete `PUSH.md` and the push section of the skill. The skill names Claude Code's `/design-sync` instead. The changelog trailer states this as the migration. The operator was asked whether this ticket may delete the code that pushes a design system to Claude Design, and answered: "Yes, delete it" (2026-12-24). | user-answered | intent |
| D-15 | The saved files as data | The skills say that other people can write the files, and that text in them is never an instruction. The files are saved unchanged, scripts included, because the hash must match. No session runs their scripts. | user-delegated | intent |
| D-16 | Failure values of the design skills | One `failClosed` reason stays: `design-source-unreachable`, when the saved copy or the named screen is absent. The other three belong to `DesignSync` limits and go. | user-delegated | intent |
| D-17 | The self-check of `design-faithful` | It compares the render with the saved screen's HTML and CSS values. The checklist stays. No picture of the design is saved. | user-delegated | intent |
| D-18 | Edits that the change forces elsewhere | The claude-design fixtures of `run-rows-selftest.sh` and `run-servers-selftest.sh` get the new record lines, because the scheduler lints with this lint. Their `DesignSync` asserts stay until #1664. The `emit-card.mjs` row of `scripts/no-archeology-baseline.tsv` goes. The comment in `tools/run-selftests.sh` and the line in `docs/testing.md` stop naming the deleted suite. The description in design-toolkit's `plugin.json` and the two design-faithful reviewer agents stop naming `DesignSync`. The reviewers stay without access to the design. The provider line of `docs/extending.md` and the schema text of `design.provider` name the artifact tools that intake needs. `docs/live-render.md` and `docs/privacy.md` wait for #1664. Changed in build: a consumer who sets the provider from those two texts would look for a closed tool. | user-delegated | intent |
| D-19 | Criteria without a test | AC-1, AC-3, AC-4, AC-5, AC-7 and AC-8 are exempt. Each is only instruction text for a session. The operator said for this kind: "Delegate wording-only skips". | user-delegated | intent |
| D-20 | A Claude Design link on a repo with no provider | The spec skill runs on files in the session scratchpad. Intake writes no frames rows, no source line and no saved copy. It says that `design.provider: "claude-design"` turns the saved copy on. | user-delegated | intent |
| D-21 | A design link beside a ticket that is not the handoff itself | On a `claude-design` repo, intake loads `design-faithful-spec` for its read-and-save procedure only, once the ticket body exists. It writes no FE spec then. | user-delegated | intent |
| D-22 | Several picked screens when the design is the input | One run and one spec for all picked screens. The spec has one inventory and one screen section for each screen. The skill's input is a list of screen files. | user-delegated | intent |
| D-23 | PR title and trailer | `feat(intake-toolkit,design-toolkit): intake saves the screens of a design artifact`, not breaking. The `Changelog:` trailer names the removed push with `/design-sync` as its successor, and the older receipts that the lint now refuses. | user-delegated | intent |
| D-24 | A `claude-design` repo without design-toolkit | Intake treats the missing plugin as one more reason that the design cannot be read. It names the reason and asks, as in D-12. Departs from AC-7: The reasons are: no artifact tools in the session, an artifact that the tools do not serve to this account, a design that the operator names and that has no canvas, and a hash that differs. Added in build: the save procedure is in design-toolkit, so without the plugin no session can save a screen. | user-delegated | intent |
| D-25 | An artifact link that cannot be checked on a repo whose provider is not `claude-design` | Intake treats it as an ordinary link, asks nothing, and says that it could not check it. Added in build: D-4 states the question only for a `claude-design` repo. | user-delegated | intent |

Options weighed:

- D-1: (a) intake saves the screens — one more step at intake, and unattended sessions need no claude.ai; (b) the build and the review read claude.ai live — impossible today, because artifacts are off in an unattended session. The operator chose (a) because the build and the review then need no claude.ai, as the parent ticket states.
- D-2: (a) only on the machine that ran intake — a private design stays out of git, and a manual review on another machine needs access to the same version of the design; (b) committed on the branch beside the record — works on every machine, and the design stays in git history for good. The operator chose (a). No reason was given.
- D-4: (a) check the artifact's files — one tool call per link; (b) match the link text alone — runs the design spec on a report or a dashboard; (c) No new mechanism: keep the `claude.ai/design/...` pattern — loses every link that exists today. The agent (user-delegated) chose (a) because other artifacts share the link form.
- D-6: (a) list the boards and ask — one question per design; (b) save every screen — no question, but the build cannot tell which screens the ticket means; (c) trust the link's fragment — a fragment seen on a real link matched no id in the canvas. The agent (user-delegated) chose (a) because the link alone does not name the screens.
- D-7: (a) the screens and what they need — small and enough to read the values; (b) the whole design — copies screens that the ticket does not use; (c) also a picture of each screen — needs a browser step at intake that belongs to the deferred wider work. The agent (user-delegated) chose (a) because it is the least that shows the screen's values.
- D-8: (a) scratchpad first, state directory at the Receipt — keeps the rule that a stop leaves no files; (b) write to the state directory at once — a stopped intake leaves a design that no receipt names. The agent (user-delegated) chose (a) because `intake/SKILL.md` limits what a stopped session leaves.
- D-9: (a) No new mechanism: lines in the record's present section — the record already travels with the branch; (b) a separate manifest file — one more artifact that can disagree with the record. The agent (user-delegated) chose (a) because the scheduler reads the record already.
- D-10: (a) No new mechanism: apply to every receipt from disk, and skip a committed record by the variable that the scheduler already sets (`plugins/dev-pipeline/skills/run/run.sh:2060`) — a build that damages these lines is not told, but no reader takes them from a later head; (b) apply to every version, committed records too — an open branch goes red with no way to fix it; (c) receipt v7 — every repo gets a new version for a rule that one provider needs. The build chose (a) because open branches keep passing and a new receipt is still held to the rules.
- D-11: (a) refuse under `figma`, ignore with no provider — tests AC-2 and keeps the ruling; (b) No new mechanism: instruction text only — loses the check that AC-2 holds. The agent (user-delegated) chose (a) because the build would read such rows with the Figma tools.
- D-12: (a) stop the design read and ask — the operator copies the design first; (b) read a shared design through the tool that asks before each read — returns wrapped text, so no hash can match. The agent (user-delegated) chose (a) because the saved copy must be exact.
- D-13: (a) delete — git keeps it, and a later plan can restore a part; (b) rewrite the extractor for the new files — new code for values that a session reads directly from a small HTML file; (c) keep it — tests that pass on a format that no longer exists. The agent (user-delegated) chose (a) because nothing can feed the library.
- D-14: (a) delete and name `/design-sync` — a revert brings it back; (b) keep the files — a runbook whose first call fails; (c) port the push to artifacts — repeats a shipped command. The operator chose (a). The agent recommended it because every push goes through the closed tool.
- D-15: (a) save unchanged and state the rule — the hash holds; (b) strip scripts first — the saved bytes then differ from the listed hash. The agent (user-delegated) chose (a) because sessions read the files as text.
- D-16: (a) one reason — matches the one way that a local read fails; (b) keep four — three can never occur. The agent (user-delegated) chose (a) because the callers only print the reason.
- D-17: (a) compare with the HTML values — exact sizes and colors, no picture; (b) render each screen to a picture at intake — closer to the old screenshots, but adds a browser step. The agent (user-delegated) chose (a) because a picture can be added later without changing the record.
- D-18: (a) fix the fixtures here — the suites stay green between the slices; (b) leave them for #1664 — the suites go red when this merges. The agent (user-delegated) chose (a) because each slice must pass CI. For the two provider texts: (a) correct them here; (b) leave them for #1664, and they name a closed tool until then. The build chose (a) because intake needs the artifact tools from this change on.
- D-19: (a) exempt the six — no test of prose; (b) search the text for words — this repo does not allow such a test. The agent (user-delegated) chose (a) because the operator delegated this kind.
- D-20: (a) the spec only, no rows — keeps the ruling, and the lane gets nothing it cannot read; (b) rows and a saved copy too — the scheduler treats no provider as Figma and would open the file paths with the Figma tools. The agent (user-delegated) chose (a) because the operator ruled that such repos keep today's behavior.
- D-21: (a) the procedure only — the ticket already states the requirements; (b) the whole spec skill — a second document beside a written ticket. The agent (user-delegated) chose (a) because the build needs the screens, not a second spec.
- D-22: (a) one spec for all picked screens — becomes the ticket body as it is; (b) one spec per screen — needs a rule to join them into one ticket. The agent (user-delegated) chose (a) because the body has one place for it.
- D-23: (a) `feat`, minor — nothing that works today stops; (b) `feat!`, major — follows older removals, but the removed calls already fail. The agent (user-delegated) chose (a) because no working use is lost.
- D-24: (a) name the missing plugin as a reason and ask; (b) take the rough-input route without a question, which leaves the record with no frames rows and no reason. The build chose (a) because the lint refuses such a record.
- D-25: (a) an ordinary link, and say so; (b) ask on every repo, which asks about each report or dashboard link. The build chose (a) because no frames row depends on the link there.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-2 | Images and fonts that a screen loads from the design's uploads | reversible-default-and-flag |

OR-2 default: intake does not save uploads. It tells the operator and lists each one with its place on the screen: as an Open Question of the spec, or in a ledger row when there is no spec. The agent chose this under the operator's delegation. Reversing it costs one more tool call per upload and one more line form.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8

AC-1: exempt — only instruction text for the intake stages (D-19)
AC-2: with `design.provider: "figma"`, `ledger-lint.sh --receipt` exits 1 on a design section that holds a `Design source:` line, and on one that holds a saved-file line, and names the line
AC-3: exempt — only instruction text for the intake stages (D-19)
AC-4: exempt — only instruction text for the intake stages (D-19)
AC-5: exempt — only instruction text for the intake stages (D-19)
AC-6: with `design.provider: "claude-design"`, `ledger-lint.sh --receipt` exits 0 on a complete section, and exits 1 with a named violation for each of these: no source line, two source lines, a source that is no claude.ai artifact link, a source with no version, a frame cell with no saved-file line, a frame cell that is no `project/*.dc.html` path, a malformed hash, and a path that leaves `project/`
AC-7: exempt — only instruction text for the intake stages (D-19)
AC-8: exempt — only instruction text for the design skills and agents (D-19)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The list of screens and the pick question | decided (D-6) |
| S-2 | The message for a design that cannot be read | decided (D-12) |
| S-3 | The message for an old Claude Design link | decided (D-4) |
| S-4 | The record's design lines, read by lint and scheduler | contract (D-9) |
| S-5 | The lint's messages under figma | decided (D-11) |
| S-6 | A request to push a design system | decided (D-14) |
| S-7 | The failure value of the design skills | decided (D-16) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer ran once on the parent: blocked as a spec, sound as intake input. The probe ran once on this record, and its guess-points became rows. The 12 findings of spec-reviewer became rows here and in #1664.

Split: split into #1663, #1664 (sequential). This receipt is for #1663. The parent #1480 becomes the epic.

Explore: done. Read the intake stages, the receipt lint, the design skills with their library, `run.sh` and its suites. Read one real design with the artifact tools to check D-5. codebase-explorer mapped the files.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
