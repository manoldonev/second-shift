# Decision record — #1452 A frame-compare skill compares static Figma frames with the running page and produces crop pairs

Receipt: v6

## Summary

Adds a `frame-compare` skill to design-toolkit. In an interactive session, it compares each Figma frame node that a ticket or PR links with the code and the running page, at the frame's width. It reports in the chat, with crop pairs in the session scratchpad, and posts nothing. Shakedown's preflight moves into a shared review-toolkit skill, `pr-preflight`, that both skills load, and its PR-head step gains the served-module head check. Other widths, hover and focus go to #1453, and the callers to #1454 and #1467.

Open regions: OR-1, how the skill confirms the browser is local: it asks the operator once. OR-2, how crop files reach disk: a screen-region capture, then a crop. OR-3, the frame's width: the skill reads at the current width and labels it.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Widths, iframe overlay, overflow, hover and focus | All go to #1453. This skill compares at the frame's width only. #1453's body now holds the iframe overlay, the overflow check, rendered hover and focus where no frame draws them, and the `:focus-visible` accessibility rule. Departs from the ticket's comment by manoldonev: it lists the window-size, more-than-one-width and hover-and-focus lessons as lessons this skill handles. | user-answered | intent |
| D-2 | Browser channel | Claude in Chrome is the one channel for computed-style reads and element crops. Computed styles are read with page JavaScript. The Chrome DevTools MCP probe moves to #1453. Departs from the ticket's Requirement 7: "Probe Chrome DevTools for agents beside Claude in Chrome for the computed-style read and element crops." | user-answered | intent |
| D-3 | Measurement on the recorded design cases | A post-merge check, PM-1, run by the operator on the four scored cases and the control. It reports recall per recorded finding and the count of wrong findings. Departs from the ticket's Requirement 8: "Measured on the recorded design cases." as a requirement of the diff. | user-answered | intent |
| D-4 | View seat | The skill reports "not reviewed: design fidelity — View seat" before any Figma call other than `whoami`, and names the seat it needs. No call budget is spent. | user-answered | intent |
| D-5 | When the skill reports "not reviewed" | Only when no Figma tool is reachable, the seat is View, or the provider is `claude-design`. The catalog and token tables are optional. Each missing entry or mapping is "cannot map: <name>". With no tables at all, it compares frame values with computed values directly. A repo whose `design.provider` is `claude-design` also gets "not reviewed: design fidelity — frames are not Figma". Departs from the ticket's Requirement 5: "No design setup or seat: 'not reviewed'." | user-answered | intent |
| D-6 | How the skill proves the server serves the PR head | Shakedown's preflight steps move into a shared review-toolkit skill, `pr-preflight`, that shakedown and frame-compare each load by name with the Skill tool. Neither skill invokes the other, so shakedown's hooks never start with frame-compare. The skill's PR-head step holds the served-code check of D-18. Departs from the ticket's Requirement 6: "reuses ... shakedown's PR-head procedure" with no change to it. Changed on the PR: the operator found following shakedown's steps by name, with a search for its file, too fragile and asked for a shared sub-skill. | user-answered | intent |
| D-7 | How the skill finds the Figma tools | By bare name (`whoami`, `get_metadata`, `get_screenshot`) under any server prefix. #1324 still owns the lane's grants. | user-answered | intent |
| D-8 | Invocation | `/design-toolkit:frame-compare <PR or ticket> [frame URL ...] [start URL] [free text]`, resolved as shakedown resolves its input. Inputs: PR or ticket (required: a PR number, PR URL, `owner/repo#N` or a ticket key); frame URL (optional, repeatable, added to the inventory); start URL (optional); free text (optional). Outputs: the chat report of D-9 and crop files in the session scratchpad. Errors: an input that resolves to no PR or ticket stops with a request for the PR. No frame link found ends with "no frame links found" and compares nothing. No reachable Figma tool or a View seat gives "not reviewed: design fidelity — <reason>". | user-answered | intent |
| D-9 | Report and crops | Crops go to the session scratchpad. The chat report holds a node table (node, result, crop paths), a differences table that names each token or component, and counts. Nothing is posted anywhere. | user-answered | intent |
| D-10 | Tests | Prose only. No script and no selftest. Every AC is exempt because no test can prove a skill's prose, and PM-1 measures the skill. | user-answered | intent |
| D-11 | Callers | This ticket changes no caller. The lane's review prompt and `/dev-pipeline:review` keep their own frame step until #1467, whose body now says so. run: `grep -n "Compare each screen with its frame" plugins/dev-pipeline/skills/run/run.sh` → 1284. From: F-26 | user-answered | intent |
| D-12 | A Figma rate-limit error mid-run | The skill makes no more Figma calls. Each remaining frame is "not compared: Figma call limit reached". Frames already compared keep their results. No retry. run: `curl -sL https://developers.figma.com/docs/figma-mcp-server/rate-limits-access/ \| grep -o "Up to 200 per day, 10 per minute"` → Up to 200 per day, 10 per minute. From: F-14, F-25 | user-answered | intent |
| D-13 | Label for a frame link that does not resolve | "not compared: frame link does not resolve: <node id>", for an error or a returned id that differs from the one asked for. run: `curl -sL https://developers.figma.com/docs/figma-mcp-server/tools-and-prompts/ \| grep -o "If the node ID is invalid[^<.]*"` → If the node ID is invalid, the error response also includes the page list. From: F-15. Departs from the ticket's Requirement 3: "lists a missing one as 'not compared: frame no longer exists'". | user-answered | intent |
| D-14 | AC ids in the ticket | The requirements are relabeled AC-1 to AC-8 with their text kept, and requirement 8 moved to `## Post-merge checks` as PM-1. | user-answered | intent |
| D-15 | Where the skill lives | `plugins/design-toolkit/skills/frame-compare/SKILL.md`, beside the plugin's other skills. run: `ls -d plugins/design-toolkit/skills/*/ \| wc -l` → 6 | codebase-derived | fact |
| D-16 | Docs that name readers | `docs/extension-points.md` adds frame-compare as a reader of `qa-context.md` and `design-tokens/*.md`. The design-toolkit `plugin.json` description lists the new skill. cited (convention): docs/extension-points.md:20 | codebase-derived | fact |
| D-17 | Rules that differ from figma-faithful and library-conformance | The skill states its own rules where they differ: "cannot map: <name>" instead of an Open Question, the library's source at the version tag when nothing is installed, and marked estimates that are never raised alone. run: `grep -n "Open Question" plugins/design-toolkit/skills/figma-faithful/SKILL.md` → 170: mark it an Open Question. From: F-4 | codebase-derived | fact |

| D-18 | What the served-module head check does | One paragraph in the `pr-preflight` skill's PR-head step, beside the stale-server row: the session confirms that the server serves the checkout as it is on disk, the PR head plus its uncommitted edits, for example by fetching a file the PR changed and finding a line the PR added, or the stub's line where a stub edits it. The method is the session's judgment. Whether a stub may stay is the stub question's. Changed in build: requiring the PR head exactly stopped a reload-on-change server that serves an approved local stub before the stub question was asked; accepting the uncommitted edits adds no unit of mechanism. | user-delegated | intent |
| D-19 | A running app that fails the head check | The skill reports why the app cannot be used and the command that fixes it. It then compares from code, labeled code-only. No finding comes from a page at the wrong head. | user-answered | intent |
| D-20 | How far the skill drives the app | Navigation clicks and typing into fields are allowed, to reach a frame's state. It never submits, saves or sends. A state that needs a stored record is compared from code, labeled. | user-answered | intent |
| D-21 | No `whoami` (the Figma desktop server) | The skill goes ahead without a seat check. | user-answered | intent |
| D-22 | No running app, but a render command is declared | The skill does not run the render command. It compares from code, labeled code-only, because interactive sessions do not start servers. run: `gh issue view 1446 --json body --jq .body \| grep -n "do not start servers"` → 22: Interactive sessions do not start servers; the operator does. | codebase-derived | fact |
| D-23 | What makes a difference accepted | A difference the designer or operator accepted, stated in the decision record or a PR comment, or a choice the PR body states, is listed as accepted, citing where. run: `gh issue view 1446 --json body --jq .body \| grep -n "accepted"` → 18: stated in the record or a PR comment, is listed as accepted. Changed in build: the ticket's dry run calls a choice the PR body states "a 'decided' line, not a defect", so the PR body joins the two sources; this adds no unit of mechanism. | user-delegated | intent |
| D-24 | How the skill reaches shakedown's preflight text | It loads review-toolkit's `pr-preflight` skill by name with the Skill tool, the same skill shakedown loads. No file search and no step names. Without review-toolkit, it uses the served-code check and the git state alone, and says so. Changed on the PR: follows D-6. | user-answered | intent |
| D-25 | Which shakedown preflight steps apply | All five steps of `pr-preflight`. Recording the SHA tested stays in each caller: frame-compare records it and reads it again before the report, because it has no `Start?` plan. No server is booted. Changed on the PR: follows D-6; the shared skill holds only the steps both callers run. | user-answered | intent |
| D-26 | The consumer template's skill list | `plugins/second-shift/templates/consumer/SECOND-SHIFT.md` adds `frame-compare` to the design-toolkit skills line. run: `grep -n "figma-iterate" plugins/second-shift/templates/consumer/SECOND-SHIFT.md` → 32 | codebase-derived | fact |
| D-27 | Reading the page at the frame's width | The skill reads `outerWidth - document.documentElement.clientWidth`, resizes the window to the width of the top-level frame that holds the node plus that difference with Claude in Chrome's `resize_window`, and reads `document.documentElement.clientWidth`, the page's layout width. When the layout width still differs (a full-screen window ignores the resize), it compares only width-independent values and lists each size, position, gap and wrap as "not compared: window <w> px, frame <f> px". Added in build: OR-3's default read at the window's current width, which compares width-dependent values at a width AC-3 and D-1 do not allow; this replaces that default and adds no unit of mechanism. Changed in build: `resize_window` sets the outer size, so a side panel or DevTools docked at a side left the page narrower than the frame; adding the outer-inner difference reaches the frame's width and adds no unit of mechanism. Changed in build: `innerWidth` includes a classic vertical scrollbar, so with one shown the page laid out narrower than the frame; reading and matching `document.documentElement.clientWidth` puts the layout at the frame's width and adds no unit of mechanism. | user-delegated | intent |
| D-28 | How the frame side of a crop pair reaches the scratchpad | The skill opens the frame URL in a Claude in Chrome tab, hides Figma's panels (Cmd+\), zooms to the selected node (Shift+2), captures the tab's whole viewport with `screencapture -R` at the page side's origin, places the node in that capture by sight and by `get_metadata`'s width-to-height ratio, and crops it. When the tab cannot open the file, the panels stay, or the node cannot be placed, no frame crop is written: the frame side is shown in the chat from `get_screenshot` and the node's frame-crop cell gives the reason. Added in build: the Figma tools return images, not files, so OR-2's screen capture had no frame on screen to capture; this adds no unit of mechanism. Changed in build: Figma draws its canvas in one `<canvas>`, so the page method gave no screen box for the node and the panels could fill a narrow window; capturing the panel-free viewport and checking the crop against the metadata ratio places the node or falls back with a reason, and adds no unit of mechanism. | user-delegated | intent |
| D-29 | Where the page side of a crop pair starts on screen | The skill asks the operator, in the same question that confirms the local browser, to close the window's side panel and any docked DevTools. With them closed, the page origin is `screenX + b` and `screenY + (outerHeight - innerHeight) - b`, where `b = (outerWidth - innerWidth) / 2` is the window border. When the operator keeps them open, no page crop is written: the page side is shown in the chat and the report says why. Added in build: the page reports only the outer-inner totals, never on which side a side panel or docked DevTools sits, so the earlier origin put each crop off the element; this adds one user-facing control, a clause in OR-1's existing question. | user-delegated | intent |
| D-30 | How a PR input reaches the ticket the frame inventory reads | The skill takes the PR's closing references (`gh pr view <pr> --json closingIssuesReferences`), else a ticket key in the PR's title, body or branch name. With none, it reads the other sources and the report says no ticket was found. Added in build: shakedown's "Resolve the PR" maps a ticket to its PRs, never a PR to its ticket, so a PR input left the ticket and its comments unread; this adds no unit of mechanism. | user-delegated | intent |
| D-31 | How the rules the shared preflight cites reach a frame-compare session | `pr-preflight` states its credential rule and the rule for a PR that changes its own `qa-context.md` or a doc, skill or script it follows; shakedown's section on those changes points at it. frame-compare states its own record lookup (`paths.plansDir`, else `docs/plans`) and its `qa-context.md` use, and never reads an `.env` file: it asks the operator once for a value that needs one, or uses the start URL. Added in build: frame-compare loads only `pr-preflight`, so rules cited as shakedown's never reached it and a proxy config or a stub diff could print a credential; this is a refactor, the `qa-context.md` rule moving from shakedown into `pr-preflight`, and one user-facing control, frame-compare's question for an `.env` value. | user-delegated | intent |
| D-32 | Where the code side and the decision record are read | At the PR head's commit (`headRefOid`), with `git show`, `git grep` and `git ls-tree`, in every mode, code-only included; the commit is fetched when the checkout lacks it. When it cannot be fetched, each node is "not compared: PR head not available". Installed library builds are read from disk unless their version differs from the head's lockfile. The config file and the token tables follow `pr-preflight`'s rule for a PR that changes a doc the run follows: when the PR changes one, the operator is asked once; the head's version is read after a yes, the base's after a no, in a session that cannot ask, and without review-toolkit; an unchanged one is read at the head. The preflight runs before readiness and the frame inventory, so they read the chosen versions. Added in build: code-only mode runs when the checkout is not at the head, so reads from the working tree compared base code and missed a record that exists only on the PR branch; this adds no unit of mechanism. Changed in build: reading the config at the head let a PR that maps its own token or sets `claude-design` steer its own design check, against the shared preflight's changed-file rule; the existing question of `pr-preflight` covers it, so this adds no unit of mechanism. | user-delegated | intent |
| D-33 | What frame-compare runs when `review-toolkit:pr-preflight` does not load | A short preflight in frame-compare: resolve the PR with `gh pr view` (a ticket through `gh issue view` or `gh pr list --search`, keeping only the ticket's own PRs by `pr-preflight`'s rule — the key in the title, the head branch or a closing line — and going on only with exactly one), read the paginated file list, fetch the head from the remote that matches the PR's repo or its head repository, take the base branch's `qa-context.md` when the PR changes it, use the listening checkout only when its HEAD is `headRefOid`, it has no untracked file and the server serves it, and keep a one-line credential rule. Anything else is code-only. Each item stands in for the preflight step of the same number; steps 4 and 5 have none. Added in build: D-24's fallback named only the served-code check and the git state, while the skill's PR resolution, head read and credential rule live only in `pr-preflight`, so a run without review-toolkit had no defined way to find the PR; this adds no unit of mechanism. Changed in build: the short form kept every open PR that mentioned the key, read no file list for the record lookup and chose no `qa-context.md` version, so it reached other results than `pr-preflight`; it now applies the shared rules those later sections rely on, and adds no unit of mechanism. Changed in build: with no start URL and no `## Targets` URL, the short form picked no checkout, so a running app at the head was compared code-only; it now picks a listening checkout of the PR's repo as `pr-preflight` step 3 does, the one at `headRefOid` when there are several, and takes the page URL from its listener, adding no unit of mechanism. | user-delegated | intent |
| D-34 | How page values from a checkout's uncommitted edits are reported | The skill lists the picked checkout's uncommitted files with the SHA and again before the report. A node whose code reads one of them is "not compared: local stub <file>" on the page side and never enters the differences; its code side is compared at the head. The report names each stub file and says the page ran at the SHA plus a local stub. Added on the PR: the served-code check accepts the PR head plus uncommitted edits (D-18), so a stub's page values read as PR differences; this adds no unit of mechanism. | user-answered | intent |

Options weighed:
- D-1: (a) all to #1453 — #1452 fits one session, narrow-width bugs wait for #1453; (b) all in #1452 — finds width bugs at once, likely overruns one build session; (c) widths here, states there — catches the clip class early, splits the iframe technique across tickets. The operator chose (a) because it keeps one build session.
- D-2: (a) Claude in Chrome only — the proven, signed-in channel, DevTools probe moves to #1453; (b) probe now, then decide — costs a session at the work machine; (c) DevTools when present — two procedures, one never run. The operator chose (a) because the dry runs proved it.
- D-3: (a) post-merge check PM-1 — operator-run, the lane does not block; (b) drop it — no number to compare later work against; (c) keep as an AC — the build cannot meet it. The operator chose (a) because no diff can show it.
- D-4: (a) stop with "not reviewed" — no budget spent, no comparison; (b) ask, then run what fits — some frames compared, budget may run out; (c) code-only — most rows "cannot tell". The operator chose (a) because a View seat's 20 calls a month cannot cover a comparison.
- D-5: (a) Figma plus a Dev or Full seat, tables optional — partial tables still compare; (b) also require the tables — repos without them get nothing; (c) require `provider: figma` — foreign repos are never compared. The operator chose (a) because the dry run found real differences with partial tables.
- D-6: (a) point at shakedown and add the probe here only — shakedown unchanged; (b) also fix shakedown here — both skills fixed, a second plugin in the PR; (c) own copy of the steps — two copies drift. The operator chose (b) so both skills get the fix at once. Changed on the PR: (d) a shared review-toolkit skill both load by name — one copy of the steps, no file search, a third skill in review-toolkit. The operator chose (d) over (b)'s step-name pointer.
- D-7: (a) by bare name, any server — works with connector, plugin or local server; (b) two namespaces like figma-faithful — connector-only machines get "not reviewed". The operator chose (a) because the skill runs only interactively. No new mechanism: in the question text — the two-namespace rule loses the connector and desktop servers.
- D-8: (a) mirror shakedown — one habit for both, frames found from all sources; (b) frame URLs required — smaller, misses frames that live only in the ticket. The operator chose (a).
- D-9: (a) chat report and scratchpad — nothing posted; (b) also a report file — one more output to keep in step. The operator chose (a) because #1455 owns posting.
- D-10: (a) prose only, exempt — smallest, nothing guarded in CI; (b) extract a helper with tests — a script and shim that guard only the easy part. The operator chose (a). No new mechanism: (a) is the no-new-mechanism option.
- D-11: (a) no callers here, a line on #1467 — the two existing steps stay until #1467; (b) point `/dev-pipeline:review` at the skill now — a third plugin in the PR. The operator chose (a).
- D-12: (a) stop Figma calls and report the rest — no retry loop; (b) wait and retry — finishes more runs, can stall a session. The operator chose (a). No new mechanism: (a) adds no retry.
- D-13: (a) "frame link does not resolve" — says what was seen; (b) keep "frame no longer exists" — claims a deletion the skill cannot see. The operator chose (a) because old frames may have moved rather than been deleted.
- D-14: (a) relabel as AC-n — the review scores by id and the probe runs; (b) leave the numbering — no probe. The operator chose (a).
- D-18: (a) curl the module URL — a precise row, with rules for the line and for servers with no module URL; (b) search loaded scripts — any bundler, needs a guard change. The operator chose neither: "I think u are overcomplicating it". The row keeps one sentence and leaves the method to the session.
- D-19: (a) code-only plus the fix command — findings now, none from a wrong head; (b) stop, like shakedown — nothing from the run. The operator chose (a).
- D-20: (a) click and type, never submit — matches the dry runs, nothing stored; (b) navigate and read only — loses filled-state rows; (c) create records under shakedown's rules — writes to the database with no guard. The operator chose (a).
- D-21: (a) ask the seat once — one question on desktop-only setups; (b) go ahead, no seat check — a View seat may spend its month's calls; (c) not reviewed — desktop-only users get nothing. The operator chose (b).
- D-23: (a) list a choice the PR body states as accepted, beside the record and PR comments — the author's stated choices stop reading as defects; (b) keep the record and PR comments only — a stated choice is raised as a difference, which the ticket's dry run rejects. The build chose (a) because the ticket's dry run names such a choice a decided line, not a defect.
- D-24: (a) load the shared `pr-preflight` skill by name — no search, works in the repo and the installed cache; (b) search the plugin folders for shakedown's file and follow its steps by name — a renamed step drifts silently. The operator chose (a), with D-6.
- D-25: (a) the shared skill holds the steps both callers run, and each caller records the SHA itself — no caller skips a step of it; (b) the shared skill holds shakedown's step 5 too — frame-compare would skip the `Start?` part. The operator chose (a), with D-6.
- D-27: (a) resize the window to the frame's width plus `outerWidth - innerWidth`, and list width-dependent values as not compared when the resize does not take — every compared value is read at the frame's width with or without side chrome, a full-screen window loses its size rows; (b) read at the current width and label both widths, the earlier OR-3 default — width-dependent values compared at the wrong width; (c) an iframe of the frame's width laid over the page — reads every value, but #1453 owns the technique (D-1). The build chose (a) because it meets AC-3 with the browser tool that exists and leaves the overlay to #1453. Which width to match: (d) `document.documentElement.clientWidth`, the layout width — correct with or without a classic scrollbar; (e) `innerWidth` — 15 px wide of the layout when a classic scrollbar shows. The build chose (d) because the layout width is what the frame draws.
- D-28: (a) open the frame in a Figma web tab with its panels hidden, capture the whole viewport and place the node by sight and by `get_metadata`'s ratio, with a chat fallback and a reason when it cannot be placed — a file for each placeable frame side, no Figma tool call spent, needs the operator signed in to Figma in that browser; (b) the Figma REST images endpoint with a personal token — a 2x file, but a token the skill does not have; (c) the frame side in the chat only — AC-4's pair is not kept; (d) the earlier canvas-region capture with Shift+2 alone — no defined region, panels can fill a narrow window and the crop shows Figma's UI. The build chose (a) because it reuses the browser and the capture the page side already uses and never writes a crop that does not show the node.
- D-29: (a) ask in OR-1's question to close the side panel and docked DevTools, and fall back to the chat when they stay — every written crop starts on the element, one more clause for the operator to answer; (b) no new mechanism: keep the origin `screenX + (outerWidth - innerWidth)` of `plugins/design-toolkit/skills/frame-compare/SKILL.md:121` at the previous head — no question, each crop off by the side chrome's width and any bottom DevTools' height; (c) take the origin from a pointer event's `screenX - clientX` — no question, but events the extension injects need not carry real screen coordinates; (d) ask which side and how large each panel is — keeps crops with panels open, a fiddly question the operator can answer wrong. The build chose (a) because it is the one origin the page can compute exactly, and the "open every crop" check catches what remains.
- D-30: (a) the PR's closing references, else a ticket key in its title, body or branch — the ticket is found with no question when the PR names it; (b) ask the operator for the ticket on every PR input — one more question each run; (c) read the PR's sources only — frames linked only in the ticket are missed. The build chose (a) because the PR already names its ticket in the usual case and AC-2 reads the ticket.
- D-31: (a) state the cited rules in `pr-preflight` and move the `qa-context.md` rule there from shakedown, with frame-compare stating its own record lookup and no `.env` read — one copy of each rule reaches both callers, shakedown's section shrinks to a pointer, frame-compare asks once when a URL needs an `.env` value; (b) no new mechanism: frame-compare also reads `plugins/review-toolkit/skills/shakedown/SKILL.md:47` and `:142` as text, as it did before the shared skill — the rules reach it, but the session loads a protocol whose other rules do not bind it and must tell which do; (c) copy the rules into frame-compare — two copies drift, the drift D-6 rejected; (d) frame-compare reads `.env` through shakedown's placeholder rules — URLs fill without a question, but a second skill takes on the secret-name filter. The build chose (a) because it gives each rule one home that both callers load and keeps frame-compare out of `.env` files.
- D-32: (a) read the code, the config file and the record at `headRefOid` with git, fetching the commit when it is missing — code-only findings describe the PR, the checkout is never switched; (b) ask the operator to check out the PR head before a code-only comparison — one more step, and a dirty checkout blocks it; (c) read the working tree — base code is compared when the checkout is elsewhere, and a record on the PR branch is not found. The build chose (a) because it needs no operator step and edits no repo file. For the config file and the token tables: (d) read them at the head — a PR that changes them steers its own check; (e) no new mechanism: apply `pr-preflight`'s changed-file rule at `plugins/review-toolkit/skills/pr-preflight/SKILL.md:22` — one question when the PR changes them, the base version otherwise; (f) always read the base — a PR that adds a needed token is never compared with it. The build chose (e) because both skills then follow one rule.
- D-33: (a) a short preflight in frame-compare covering PR resolution, the fetch remote, the checkout at the head with the served-code check, and the credential rule — the D-24 fallback runs, and a few lines repeat `pr-preflight` in short form; (b) stop with "install review-toolkit" when the shared skill does not load — no copy, but frame-compare does nothing without review-toolkit, against D-24; (c) declare review-toolkit a dependency in design-toolkit's manifest — the copy is gone only where the installer honors it, and a pinned older review-toolkit still lacks the skill; (d) keep (a) but match `pr-preflight`'s rules where the later sections rely on them (ticket's own PRs, the paginated file list, the `qa-context.md` version, untracked files) — a few more lines in the copy, and a run without review-toolkit picks the same PR, record and file version. The build chose (d) because D-24 binds the fallback and the drift was where the short form gave other results, not that it was short. Item 3 with no URL: (e) pick a listening checkout of the PR's repo, the one at the head when several, and use its listener's address — a running app at the head is compared, as `pr-preflight` step 3 does; (f) code-only without a URL — a running app is never used, against AC-5. The build chose (e) because AC-5 allows code-only only when no app runs or the app fails the head check.
- D-34: (a) label each node whose code a stub edits "not compared: local stub" on the page side — no stub value reads as a PR defect, the code side still compared; (b) drop every page read when any uncommitted edit exists — a one-line stub loses the whole page side. The operator chose (a).

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | How the skill confirms the Chrome browser is the local one | reversible-default-and-flag |
| OR-2 | How crop files reach the scratchpad | reversible-default-and-flag |
| OR-3 | The frame's width when the window differs | reversible-default-and-flag |

- OR-1 default: the skill lists the connected browsers and asks the operator once which one is in front of them. The agent chose it, because no tool reports which machine a browser runs on. Reversing it costs one paragraph of the skill.
- OR-2 default: the skill captures the screen region with `screencapture -R` and crops it with `sips`, into the scratchpad. When no file can be written, the pair is shown in the chat and the report says so. The agent chose it, because the browser and Figma tools return images to the model, not files. Reversing it costs one paragraph.
- OR-3 default: the skill reads at the window's current width and labels each node with that width and the frame's. The agent chose it, because other widths belong to #1453. Reversing it costs one paragraph. Superseded by D-27.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7 AC-8

AC-1: exempt — skill prose; no test can prove it; PM-1 measures it (D-10)
AC-2: exempt — skill prose; no test can prove it; PM-1 measures it (D-10)
AC-3: exempt — skill prose; no test can prove it; PM-1 measures it (D-10)
AC-4: exempt — skill prose; no test can prove it; PM-1 measures it (D-10)
AC-5: exempt — skill prose; no test can prove it; PM-1 measures it (D-10)
AC-6: exempt — skill prose in two skills; no test can prove it (D-10)
AC-7: exempt — skill prose; no test can prove it (D-10)
AC-8: exempt — skill prose; no test can prove it (D-10)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The `/design-toolkit:frame-compare` command and its arguments | contract (D-8) |
| S-2 | Chat report: node table, differences, counts | decided (D-9) |
| S-3 | Crop files in the session scratchpad | decided (D-9) |
| S-4 | Readiness lines and "not reviewed" outcomes | decided (D-5) |
| S-5 | The View-seat stop | decided (D-4) |
| S-6 | "frame link does not resolve" line | decided (D-13) |
| S-7 | "Figma call limit reached" lines | decided (D-12) |
| S-8 | Shakedown's PR-head step with the served-module check | decided (D-6) |
| S-15 | The `pr-preflight` skill in review-toolkit, loaded by shakedown and frame-compare | decided (D-6) |
| S-9 | Extension-points rows and the plugin description | decided (D-16) |
| S-13 | Code-only fallback after a failed head check | decided (D-19) |
| S-14 | The consumer template's design-toolkit line | decided (D-26) |
| S-10 | Other widths, scroll, hover and focus | out-of-scope — #1453 owns them (D-1). |
| S-11 | Crops attached to a PR comment | out-of-scope — #1455 owns posting, after the operator's yes each time. |
| S-12 | review-lead and lane callers | out-of-scope — #1454 and #1467 wire them (D-11). |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: two blockers and ten gaps, all closed by the interview. The body was amended with the operator's answers and relabeled AC-1 to AC-8. The implementability probe raised 11 guess-points: 4 became the operator's rows, 5 became fact rows, and 2 became OR-2 and OR-3.

Split: not split. The register reached 26 rows, but the epic already cut the seams into #1453 to #1455. What is left is one skill file and one shakedown row.

Explore: done. Read figma-faithful, library-conformance, shakedown's preflight, extension-points.md, config-lint's design keys, live-render.md, and the lane's frame steps.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: requirement 8 moved to Post-merge checks as PM-1 (D-3)

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: reuse-and-seams opus 6 · external-tool-surface opus 6 · operator-machine-safety opus 6 · verifiability-and-sizing opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 0 · questions added 3 (D-11, D-12, D-13)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | reuse-and-seams | Four of five setup items have a source; whoami, seat and local-browser checks are new (`docs/live-render.md:17-19`) | already-had | already had — D-5 |
| F-2 | reuse-and-seams | design-toolkit can name shakedown in prose; invoking it arms its guard (`shakedown/SKILL.md:4-24`) | already-had | already had — D-6 |
| F-3 | reuse-and-seams | Shakedown skips the stale-server row when the server reloads on change (`shakedown/SKILL.md:209`) | already-had | already had — D-6 |
| F-4 | reuse-and-seams | figma-faithful and library-conformance rules differ from the ticket in four places (`figma-faithful/SKILL.md:170`) | new | became D-17 |
| F-5 | reuse-and-seams | Design frames, departures and the branded-surface section give text to point at (`figma-faithful-reviewer.md:125-137`) | not material | not material — sources the build reads; no choice |
| F-6 | reuse-and-seams | Width and hover-focus lessons overlap #1453 (`#1453 items 1, 3`) | already-had | already had — D-1 |
| F-7 | external-tool-surface | design-toolkit has no hooks; frame-compare runs with no guard (`shakedown/SKILL.md:4-9`) | not material | not material — no new guard; the skill only reads and navigates |
| F-8 | external-tool-surface | Navigation, clicks and resize pass shakedown's guard (`shakedown-guard.sh`) | not material | not material — no new guard; prose rules cover clicks |
| F-9 | external-tool-surface | Reusing shakedown's guard would deny every page script (`shakedown-guard-selftest.sh:67`) | already-had | already had — D-6 |
| F-10 | external-tool-surface | Crop paths and caffeinate pass as unclassified Bash (`shakedown-guard.sh`) | not material | not material — crops go to the scratchpad by D-9 |
| F-11 | external-tool-surface | Nothing counts Figma calls or checks the seat (`grep -rn whoami plugins`) | not material | not material — D-4 and D-12 handle it in prose |
| F-12 | external-tool-surface | A guard would need to cover review-lead's subagent pass (`#1454`) | not material | not material — no guard is added |
| F-13 | operator-machine-safety | whoami is remote-only; desktop server registers as figma-desktop (Figma docs) | already-had | already had — D-7 |
| F-14 | operator-machine-safety | View seats get 20 calls a month; Dev or Full 200 a day at 10-20 a minute (Figma docs) | new | became D-12 |
| F-15 | operator-machine-safety | get_metadata errors on an invalid node id, with the page list (Figma docs) | new | became D-13 |
| F-16 | operator-machine-safety | No documented call says which machine a browser runs on (Claude Code Chrome docs) | not material | not material — OR-1 holds the default |
| F-17 | operator-machine-safety | Chrome DevTools MCP has get_css_styles, element screenshots, emulate (its tool reference) | already-had | already had — D-2 |
| F-18 | operator-machine-safety | A claude-design provider has no Figma node ids (`config-lint.sh:326`) | already-had | already had — D-5 |
| F-19 | verifiability-and-sizing | The design cases live in the private strategy repo, not in second-shift | already-had | already had — D-3 |
| F-20 | verifiability-and-sizing | The case files are prose; measurement is an operator-run session | already-had | already had — D-3 |
| F-21 | verifiability-and-sizing | Deterministic parts could be a lib script with node tests (`design-faithful/lib`) | already-had | already had — D-10 |
| F-22 | verifiability-and-sizing | A skill with no agent or config key needs no dispatcher exception (`check-dispatchers-and-readers.sh`) | not material | not material — nothing to decide |
| F-23 | verifiability-and-sizing | Requirements 7 and 8 cannot run in a build session | already-had | already had — D-2, D-3 |
| F-24 | verifiability-and-sizing | Six of eight cases had dead ids, so recall rests on few cases | not material | not used — did not hold: four scored cases and a control now have live frames |
| F-25 | premortem | The budget follows the plan owning the file, so a run can stop midway | new | became D-12 |
| F-26 | premortem | The lane review already has its own frame step (`run.sh:1284`) | new | became D-11 |
| F-27 | premortem | The measurement may mostly show dead-link rows | not material | not used — did not hold: the recorded cases have live frames |
| F-28 | premortem | Shakedown took 12 follow-up PRs after it shipped | not material | not material — no decision follows from it |
| F-29 | premortem | Shakedown's head check proves nothing on a Vite server (`shakedown/SKILL.md:209`) | already-had | already had — D-6 |
| F-30 | premortem | figma-iterate has had no change of its own since it shipped | not material | not material — weak evidence, no decision |

### Snapshot

    # Snapshot — #1452 (written before the fan-out pool was read)
    
    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | Seam with #1453: widths, iframe overlay, overflow, hover, focus, :focus-visible | open — recommend: all to #1453; #1452 renders at the frame's width only |
    | D-2 | Req 7, Chrome DevTools for agents | open — recommend: Claude in Chrome is the channel; DevTools out of this ticket |
    | D-3 | Req 8, measured on recorded design cases | open — recommend: PM-1, operator-run; a build session cannot run it |
    | D-4 | View seat | open — recommend: "not reviewed: design fidelity — View seat" before any Figma call |
    | D-5 | Minimum design setup for "not reviewed" vs reduced coverage; claude-design provider | open — recommend: Figma access + Dev/Full seat required; catalog/token tables optional (gaps → "cannot map") |
    | D-6 | Head check: shakedown reference + served-module probe | open — recommend: frame-compare follows shakedown's preflight by reference, adds the probe itself; shakedown unchanged |
    | D-7 | Figma tool namespaces | open — recommend: find tools by bare name, any server |
    | D-8 | Invocation and inputs (slash form, decision record of a foreign PR) | open — recommend: mirror shakedown's `<PR or ticket> [start URL] [free text]` |
    | D-9 | Crops: where kept, how shown | open — recommend: scratchpad; paths in the chat report; nothing posted (#1455 owns posting) |
    | D-10 | Docs naming readers (extension-points.md qa-context and design-tokens rows; plugin.json description) | updated in the same PR — the table lists each file's readers |
    | D-11 | Skill location | plugins/design-toolkit/skills/frame-compare/SKILL.md — six sibling skill dirs |
    
    Facts held: no AC block in the ticket (spec-reviewer); skill is prose, no script, so no selftest; config-lint allows design.provider figma|claude-design and only provider/liveRender keys; figma-faithful tolerates two Figma namespaces (SKILL.md:29-34); shakedown step 4 proves head via git state + start time + "reloads on change" declaration (SKILL.md:188-216); design-toolkit plugin.json declares no dependency on review-toolkit; knowledge source none declared.

</details>
