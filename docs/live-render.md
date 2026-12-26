# Live render — wiring a consumer render harness

`design.liveRender` names two repo-owned commands. `/dev-pipeline:run` uses them for a **route
smoke** after every build: for each screen the ticket's record declares, it renders the route and
asserts one value the design says must be on it — and, when the smoke command takes `{textScale}`,
that no text overflows or is clipped at 1× and at 2× text size. The build and review sessions use the same render
command to look at what they built and compare it with the design frame. Nothing in the lane diffs
pixels; the fidelity judgment is the review session's.

Without `design.provider`, nothing arms. With it, every ticket's record must say which screens it
renders (or that it renders none) — see [Arming](#arming-per-ticket) below.

## Config

```jsonc
"design": {
  "provider": "figma",
  "liveRender": {
    "command": "yarn render:verify --route {route} --state {state} --out {out}",  // required
    "smokeCommand": "yarn render:smoke --route {route} --must-show {mustShow} --text-scale {textScale}",   // required once a record declares frames; {textScale} optional
    "readyProbe": "http://localhost:3000/system/status",                           // optional pre-check URL
    "servers": [                                                                   // optional: servers the run starts
      {
        "name": "api",
        "start": "cd \"$(git rev-parse --path-format=absolute --git-common-dir)/../../api\" && ./start.sh --port {port} --env-file {envFile}",  // runs in the ticket worktree
        "port": 3000,                                                              // one fixed port
        "readyUrl": "http://localhost:{port}/system/status",
        "envFile": "../api/.env",                                                  // optional, main-checkout-relative
        "envTemplate": "../api/.env.example"                                       // optional, needs envFile
      }
    ]
  }
}
```

Both commands run in the ticket's worktree, never the main checkout.

## The command contracts

Your scripts own **boot, auth, screenshot and the assertion**. The scheduler owns the row list,
the substitution, the PNG hashes and the outcome.

`command` — render one state of one route:

- **`{route}`** — the app-relative leaf below your feature mount path (e.g. `prospects`,
  `prospects/new`). The harness owns any shell/org/tenant prefix; operator-specific segments come
  from the operator's env, never from second-shift config.
- **`{state}`** — optional. The state named by the record's `RS-n` row (e.g. `filters expanded`).
  Your harness maps the name to whatever it takes to reach that view.
- **`{out}`** — an absolute PNG path. Emit exactly one non-empty screenshot there.

`smokeCommand` — assert one route shows one thing, and fits it at enlarged text:

- **`{route}`** — as above.
- **`{mustShow}`** — the row's `must-show` cell: a data-test id or a copy string taken from the
  frame. Exit non-zero unless the route renders and shows it.
- **`{textScale}`** — optional, a unitless multiplier: `1`, then `2` (WCAG 1.4.4's 200% resize-text
  bar). When the template takes it, the scheduler runs the command twice per row, once at each
  scale, and **at each scale** the command must exit non-zero unless the must-show value is
  satisfied **and** no text overflows or is clipped.
  - **Scale the text only**, e.g. the root font-size × `textScale`; the viewport and px-sized boxes
    stay put. Not page zoom or `deviceScaleFactor`: those scale fixed-px boxes along with the
    text, so a fixed-px box that clips enlarged text never shows.
  - **Overflow or clipping** is an element whose `scrollWidth`/`scrollHeight` exceeds its client
    box. Whether an intentional `text-overflow: ellipsis` is whitelisted is your harness's call.
  - Without `{textScale}` the smoke runs once per row as before, and each run prints
    `scaled smoke: not configured (smokeCommand takes no {textScale})` once, in its output and in
    the PR's run block. That note is never a red.
  - A harness that takes `{textScale}` and ignores it runs green; second-shift cannot see that.
    The catch is your detector's.

Both:

- **Placeholders appear UNQUOTED** in the template, `{textScale}` included. The scheduler shell-quotes each substituted
  value itself — a state is human prose with spaces — so `--state {state}` is correct and
  `--state "{state}"` delivers a literally-quoted argument. Values reach the harness verbatim,
  query strings and punctuation included.
- **Exit code** — non-zero on any failure, with a one-line actionable message (e.g. `API not
  reachable on :3000 — start the backend dev server`). The smoke log is what the next build
  session reads as its findings.

**`readyProbe`** — your harness's external prerequisite, typically a backend health endpoint. When
set, the scheduler curls it (up to three tries) before rendering; a 2xx or 3xx is ready. Not ready
ends the run as `env-not-ready` — start the service and re-launch with `--resume` — instead of
spending a red attempt on an environment the branch cannot fix. With `readyProbe` and no `servers`,
the operator starts that service; the onboard grill notes it.

## Servers the run starts

**`servers`** — the services your render needs that your harness does not boot, such as a sibling
backend. On a ticket whose record has `RS-n` rows, `/dev-pipeline:run` starts each entry once per
run, before the first build, and keeps it up through every build, smoke and review.

- **Port.** Each entry takes one fixed `port`, the one your harness calls, and the run substitutes
  it for `{port}` in `start` and `readyUrl`. When another process already holds that port, the run
  ends as `env-not-ready` before it starts the server. No other port is tried, and that listener is
  never reused and never killed.
- **Env file.** `envFile` and `envTemplate` resolve against the main checkout. `{envFile}` in
  `start` becomes that absolute path, shell-quoted. Before the claim, a missing `envFile` is copied
  from `envTemplate`; with neither on disk the run ends `env-not-ready`. An existing file is never
  overwritten. `/second-shift:doctor` warns about a missing `envFile` with no template to copy.
- **Start.** `start` runs in the ticket worktree, as the leader of its own process group, so a
  relative path in it resolves against the worktree, not the main checkout. The worktree sits at
  `<parent>/<repo>-worktrees/<issue>`, so `../api` does not reach a sibling checkout. Reach it
  through the main checkout, as the example does: `git rev-parse --path-format=absolute
  --git-common-dir` prints `<main checkout>/.git`, and `/../..` from there is its parent. The
  command prepares any sibling checkout itself: install, build, pick the ref. What it leaves on
  disk is yours to clean up. Its output goes to `<state>/server-<name>.log`.
- **Ready.** The run polls `readyUrl` until it answers 2xx or 3xx, within `RUN_LANE_TIMEOUT`.
- **Ownership.** After the start, before the smoke and before each review, each server's port must
  be held by the process group the run started. At the same two points the ticket worktree must be
  at the PR head; a worktree off it ends the run as `env-worktree-diverged`.
- **Failure.** A start command that exits early, a `readyUrl` not ready in time, or a listener on
  the port outside the group ends the run as `env-not-ready` (exit 2, no round spent), naming the
  server and its log. The servers already started are stopped first.
- **Stop.** The run stops each group (TERM, then KILL after 10 s) at every exit, an interrupt
  included. It records each group in `.claude/pipeline-state/run-<issue>/servers`. A killed run
  leaves its servers up; the next launch for the ticket stops them after its claim, but only when
  the group leader's start time and command still match the record.
- **Prompts.** The build and review prompts name each server's base URL,
  `http://localhost:<port>`, and its `readyUrl`.
- **Frontend server.** Declare the frontend dev server as an entry too, after the backend entry.
  It takes the fixed port that its backend allows, for example in its CORS list. That can be the
  port of your harness's own `webServer`: the harness does not run during a lane run, so the two
  never collide. Its `start` command points it at the backend entry's port, for example through
  the env override your harness uses for a local API.
- **Headless browser.** Under `figma` or no provider, on a ticket with `RS-n` rows and started
  servers, the review gets a headless browser on those servers. See "What the sessions do with
  it".
- **lsof.** The ownership check reads listeners with `lsof`. Without it the run refuses before the
  claim as `env-lsof`.
- **Interactive work.** A `--handoff` run (`/dev-pipeline:build`), `/dev-pipeline:review` and the
  interactive skills start nothing: there the operator starts the servers.

## What the smoke does

After a build round's checks are green, for each `RS-n` row in the record's design section (read
from the record's first commit on the branch, never the head):

1. renders the row through `command` and requires exit 0 and a non-empty PNG at `{out}`;
2. hashes the PNG — two declared states that render byte-identical images are red, because that is
   a harness ignoring `{state}` and shooting the same view twice;
3. requires a `must-show` value on the row, then runs `smokeCommand` with it — at text scale `1`
   and at `2` when the template takes `{textScale}`. Both scales run even when `1` is red, and a
   red names the row, the scale and the substituted command
   (`RS-1 at text scale 2: smoke failed: <command>`), so the build session can re-run it.

The render in steps 1–2 stays one default-scale render per row: `{textScale}` is substituted only
in `smokeCommand` and reaches `command` literally. The scaled smoke doubles the smoke invocations
per row (2N harness boots for the reference harness below). Like every lane command, each invocation
is bounded by `RUN_LANE_TIMEOUT` (default 1800 s); one that runs past it is red.

Any red spends one attempt on the checks-red counter (`RUN_CHECKS_RED_MAX`, default 3), never a build
round; the smoke log goes to the next build session. A record that declares frames on a repo with
no `command` or `smokeCommand` configured ends the run as `env-smoke-unconfigured`.

**Rendering must be deterministic enough for step 2.** Pin what varies between runs: animations
and transitions, live timestamps and relative-time strings, randomly seeded fixture data, font
loading, scrollbar and viewport differences, and text size (a smoke at `{textScale}` 2 must not
leak its scale into the next render). When two states legitimately look identical, merge or
re-scope the rows at intake.

## Arming, per ticket

Config `design.provider` must be set, and the ticket's intake record must carry a
`## Design frames` section (`## Design` is read the same way) in one of two forms — one row per
screen and state, written at intake by `/intake-toolkit:intake`'s Receipt stage:

```markdown
## Design frames

| RS | route | state | frame | must-show |
| --- | --- | --- | --- | --- |
| RS-1 | /imports | empty | https://www.figma.com/design/AbC123/Imports?node-id=815-2201 | Nothing imported yet |
| RS-2 | /imports | loaded | 815:2240 | data-test=import-row |
```

…or the explicit disarm, `Design: none — <reason>`. Neither form on a provider repo, and the run
refuses before it claims (`env-design-undeclared`). The full row schema is in the
`interviewing-baseline` skill ("Design frames").

## What the sessions do with it

- **Build.** On a ticket with frames, the build prompt names the sequence of the configured
  provider. Under `figma` (and with no provider set) it is the `figma-faithful` sequence: read
  every frame id first and write the token and component plan. Under `claude-design` it is the
  `design-faithful` sequence: read the frame of every row and
  write the translation plan (each component with its reason, each sized node's dimensions). Both
  then have a subagent critique the plan against the frames, render every screen with `command`,
  open the PNG, compare it with its frame and fix what differs. Under `figma` or no provider, the
  build is granted the Figma read tools of any MCP server. The review is granted them too, and
  with the headless browser below also that browser's tools and `design-toolkit:frame-compare`.
  Under `claude-design`, neither session gets a design tool.
- **The frame cell.** Under `figma` or no provider, both prompts state the rule: a `frame` cell
  holds the screen's figma.com node URL, opened with the Figma tools by the Figma MCP server's URL
  rule, and a branch URL's file is its branch. A bare node id is a node of the one design file
  that the ticket or its comments link: the distinct file keys of `figma.com/design/`, `/file/`
  and `/proto/` links. With no such file, or more than one, the build skips only the rows it
  cannot resolve and names them in the PR body. Under `claude-design`, a `frame` cell is one of two
  kinds, and one record can hold both: a file committed in the repo, or a screen that intake saved.
- **A committed frame.** The cell is the path of the file from the repo root, such as
  `docs/design/imports.html` or `docs/design/imports.png`. It needs no other line in the record: git
  pins it. A fresh run checks before the claim that the base branch holds the file. A run with a
  committed record checks the ticket's branch instead. A cell that names neither a committed file nor
  a saved screen ends the run as `env-design-unsaved` (exit 2). The message names the row and the
  cell, and says to commit the file or correct the cell. Both sessions read the file in the ticket's
  worktree, as data. A pull request that changes a frame file gets a `[blocker]` when neither the
  ticket nor the record asks for the change. The commit that adds a frame file that the base branch
  lacks gets none.
- **The saved screens of a Claude Design.** The cell is a path such as `project/Imports.dc.html`
  that has a saved-file line in the section. Intake saves the screens in
  `.claude/pipeline-state/<issue>-design/` of the main checkout, on the machine where it ran, and
  the record holds the sha256 of each file. No session of a run reads claude.ai, and a later edit
  of the design does not change the ticket. The run compares each file with its hash before a
  session starts: a fresh run before the claim, a run with a committed record before its servers.
  A file that is missing or differs ends the run as `env-design-unsaved` too. The message names each
  file and what to do. Before each build and
  each review, the run puts a fresh copy in its scratch dir, and the prompt names that directory.
  The session reads the HTML and CSS values as data, and compares the render with them.
  `/dev-pipeline:build` has no scratch dir, so its prompt names the state directory.
- **Review.** The review session renders every screen at the PR head with `command` and compares
  it with its frame. If it cannot render, it cannot approve: it posts `verdict: needs-work` with a
  line `reason: render-unavailable`, and the scheduler stops the run as `env-not-ready` without
  spending a round. Under `figma` or no provider, when no single design file resolves a bare id,
  or a frame cannot be opened, it posts `reason: frames-unlocatable` instead. The scheduler stops
  the same way and tells the operator to fix the ticket's link or the Figma access, then
  `--resume`. Under `claude-design`, a frame that the review cannot open gets the same
  reason, and the scheduler's message names the committed path or the saved copy, and the record.
- **The headless browser.** Under `figma` or no provider, when the record has `RS-n` rows and the
  run started `servers`, the review spawn gets an MCP config with one server, `lane-browser`: a
  pinned `@playwright/mcp`, run headless in an isolated profile, its output in the run's scratch
  dir. It drives the installed Google Chrome. The review prompt then tells the session to load
  `design-toolkit:frame-compare` and compare each screen through that browser, and gives it the
  PR head, the base branch, the worktree, the record and each server's base URL. A difference
  from a frame is a `[blocker]`. A comparison that could not run, for example with no Chrome on
  the machine, is a `not reviewed: design fidelity — <reason>` line in `## Notes` and does not
  block an approve by itself. The build, pass 1 and the plain review get no browser.
  Set `design.liveRender.storageState` to the Playwright storage-state file that the harness
  keeps (see "Reference harness shape") to give that browser the harness's login. An absolute
  path is used as is; any other path resolves against the main checkout, as `envFile` does. When
  the file exists, each review spawn passes it to `lane-browser` with `--storage-state`. When it
  is missing, the run logs one line at that spawn and the browser starts without a login. A
  storage state holds cookies and the local storage of each origin, and an origin includes its
  port: a state minted on another port than the one the lane frontend serves on carries no local
  storage there. The run never creates, refreshes or checks the login. An expired one serves a
  login page, which frame-compare reports as a `not reviewed` note. The run never names the path
  in a prompt.

## Your own Chrome for an interactive comparison

In a session with an operator, `/design-toolkit:frame-compare` can read the page in your own Chrome,
with your logins, through a Playwright MCP server named `playwright-extension`. Without that server
it uses Claude in Chrome, which needs no setup here. An unattended run never uses either one.

Set it up once per machine:

1. Install the
   [Playwright Extension](https://chromewebstore.google.com/detail/playwright-extension/mmlmfjhmonkocbjadbfplnigmagldckm)
   from the Chrome Web Store, in the Chrome profile that holds your logins.
2. Add the server entry. Keep its name: frame-compare finds the server by it.

   ```bash
   claude mcp add playwright-extension --scope user -- npx -y @playwright/mcp@0.0.88 --extension --file-paths absolute --cdp-timeout 120000
   ```

3. Start a new session. At the first browser call, a connect page opens in Chrome. Approve it there.
   `--cdp-timeout 120000` gives you two minutes, not 30 seconds.

- **Another Chrome profile.** The server looks for the extension in the `Default` profile. For
  another one, add `--profile-dir-name "Profile 1"` to the entry, with that profile's directory name.
- **macOS 27.** The app that hosts the session, such as your terminal or editor, needs "Google
  Chrome" under System Settings > Privacy & Security > Files & Folders. Without it the server says
  `Playwright Extension not found`, although the extension is installed.
- **The token.** With the extension's token in `PLAYWRIGHT_MCP_EXTENSION_TOKEN`, in the `env` of the
  server entry, the connect page is skipped. The token belongs to one Chrome profile. It is a secret:
  a client that has it connects to your browser without your approval. Never commit it.
- **A lost tab.** Chrome takes the tab away from the server when the page holds a frame of another
  extension. frame-compare opens the page once more, and then goes on in Claude in Chrome. To avoid
  it, turn that extension off for the site.

What the session can reach and where its files go: [`privacy.md`](privacy.md).

## Reference harness shape (Playwright, MIFE-in-shell)

A worked example: a Vite MIFE mounted in a platform admin shell, backed by a sibling BE.

- **Playwright config** with two projects: a `setup` project (auth) and a `render` project
  (`dependencies: ['setup']`, consumes the storage state). `webServer` boots the FE dev server
  with the local-API env override; the BE is probed, not booted by the harness (a sibling-relative
  path breaks inside worktrees). Configure it under `servers` to have the run start it, or start it
  yourself.
- **Hybrid auth** — the setup project refreshes a Playwright `storageState` file via the real
  signin flow (through the FE dev proxy, using an API `request.newContext()` — no browser page)
  **when credentials are present in env** (`E2E_USERNAME`/`E2E_PASSWORD`); otherwise it consumes
  an existing, manually exported state file as-is. State lives at a gitignored path.
- **Render spec** — `goto` the composed URL, deterministic wait (network idle + fonts + an
  optional selector), `page.screenshot({ path: out, fullPage: true })`.
- **Smoke spec** — the same `goto` and wait, then assert the `must-show` value: a `data-test=`
  prefix selects by test id, anything else by visible text. With `{textScale}`, set the root
  font-size to its multiple before the wait, then fail on any text element whose
  `scrollWidth`/`scrollHeight` exceeds its client box.
- **CLI wrappers** — parse the flags, set env, spawn `playwright test` with the matching config,
  propagate the exit code. Wire them as the package scripts the two config commands name.

## Worktree traps (both bite silently — design for them)

1. **Never reuse a foreign dev server.** Runs execute in the ticket's worktree; if the operator's
   own dev server already holds the port, `reuseExistingServer: true` would screenshot the **main
   checkout's** code and pass. Default reuse **off** (fail loud on port collision via
   `strictPort`) and gate interactive reuse behind an explicit env opt-in.
2. **Gitignored state does not exist in fresh worktrees.** Accept an absolute-path env override
   for the auth-state file (e.g. `E2E_AUTH_STATE`) so a worktree run can point at the operator's
   maintained state — or set the credential env vars and let the setup project mint a fresh one.
   Point `design.liveRender.storageState` at the same file so the review's headless browser loads
   it too.

Before the first armed run, have the harness's dependencies up and confirm both commands run green
by hand once from a worktree.
