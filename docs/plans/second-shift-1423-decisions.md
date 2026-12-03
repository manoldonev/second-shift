# Decision record — #1423 Shakedown does less than a one-sentence manual QA prompt when qa-context.md declares little

Receipt: v6

## Summary

`/review-toolkit:shakedown` takes what it needs from the operator's prompt, then from `qa-context.md`, then from the repo. It can boot the app in process, and read stored records through that boot, with no declaration. It runs old-record scenarios on a throwaway database. The change is prose in `plugins/review-toolkit/skills/shakedown/SKILL.md`, `docs/privacy.md` and `docs/extension-points.md`.

Open regions: OR-1, how the run knows that a boot loads the PR's code. Default: a build older than the PR head puts the scenario under "Not run live".

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How a throwaway boot stays away from real systems | It replaces every outside connection: the database, the queue, the cache, email and other services. Before it connects, the run checks that the database address is the throwaway one. On a mismatch it starts nothing. A scenario that needs a real other service goes under "Not run live". run: `sed -n 8,18p` on one consumer's config loader → the `.env` host replaces the host that the run sets. From: F-8, F-11, F-29 | user-answered | intent |
| D-2 | What hard rule 1 lets the run start | A throwaway database, and the app booted against it. Both listen on loopback only, and the run stops both. A boot on the real database still opens no port. Departs from the ticket's Open for intake: it allowed any process that the run starts itself, and this row allows only these two. | user-answered | intent |
| D-3 | Who permits a direct upstream write, or a write on a target that maps to no checkout | The operator's prompt or `qa-context.md`. The repo alone never does. Without a permission, the scenario goes under "Not run live", and the report says what to type. Departs from the ticket's Expected 1 and What does not change: the ticket took each thing from any source and said that the prompt relaxes no hard rule, and this row excludes the repo here and lets hard rule 2 accept a typed permission. | user-answered | intent |
| D-4 | What free text in the prompt does | It directs the run. It can add, narrow or focus scenarios and choose the channel, within the hard rules. With no limit in it, the full list is built. Inputs: a PR or a ticket (required), a start URL (optional), free text with a role, values, scope, channel or permission (optional). Outputs: the chat report, which names what the text left out. Errors: none — a stop is a report whose last line is the operator's next command. | user-answered | intent |
| D-5 | What the run does when no server runs | It continues with the scenarios that an in-process boot can run, from a checkout at the PR head. The preflight checks of the checkout run on that checkout. The browser and route scenarios go under "Not run live", with the command that starts the server. run: `sed -n 88p;155p` on the skill → both stop the run after the list. From: F-13, F-27. Departs from the ticket's What does not change: the ticket kept the server check as it is, and this row no longer stops the run on it. | user-answered | intent |
| D-6 | What an in-process boot on the real database may do while it starts | Nothing that others share. It starts no consumer on a shared queue and no scheduler, and it creates no index. A queue in the app's own memory is allowed. These limits bind a declared boot too. When a boot cannot meet them, the scenario goes under "Not run live". run: `sed -n 33,39p` on a consumer's event library → the startup hook starts the polling. From: F-2, F-4, F-14, F-18, F-26. Departs from the ticket's Expected 2: the ticket forbade every queue consumer and named no index, and this row allows an in-memory queue and forbids index creation. | user-answered | intent |
| D-7 | Whether a write that the app itself makes upstream needs a permission | No. The run may call any app route or service on its own test rows. The report names each upstream write that this caused. Only a write that the run makes directly to the other system needs the permission of D-3. run: `sed -n 69,74p` on a consumer's member service → its invite route sends an upstream invite. From: F-16 | user-answered | intent |
| D-8 | Which version of a PR-changed repo doc, skill or script the run follows | The rule for a changed `qa-context.md` also covers each doc, skill and script that tells the run what to do. The app's own code is always the PR's version, because it is under test. | user-answered | intent |
| D-9 | Where the post-merge item of "Done when" goes | It moved to `## Post-merge checks` as PM-1. | user-answered | intent |
| D-10 | Which rules of the skill still need a declared source | Each of these lines takes the first source that has the thing. run: `grep -n declare plugins/review-toolkit/skills/shakedown/SKILL.md \| cut -d: -f1` → 13 22 31 50 59 87 88 160 162 165 167 183, and lines 56, 63 to 67 and 169 say the same without that word. Lines 31 and 59 stay true. | codebase-derived | fact |
| D-11 | Which docs the change makes false | Two. `docs/privacy.md` says that no listening server is started and that only named `.env` variables are read. `docs/extension-points.md` says that only the consumer's helper reads credentials. run: `grep -ln "no listening server\|only by your own helper" docs/*.md` → docs/extension-points.md, docs/privacy.md | codebase-derived | fact |
| D-12 | Secrets in stored records and in source files | Hard rule 5 covers both. Read-back output is redacted by field name, as helper output is. A credential in a config file that the run reads is masked before it is printed. run: `grep -n "Never print a credential" plugins/review-toolkit/skills/shakedown/SKILL.md` → 26. From: F-28, F-30 | codebase-derived | fact |
| D-13 | The server URL when no target is declared | The address of the listener that preflight maps to the checkout. It is not a guess. run: `grep -n "lsof -nP" plugins/review-toolkit/skills/shakedown/SKILL.md` → 78, which lists each listening process | codebase-derived | fact |
| D-14 | How the run knows that an in-process boot loads the PR's code | Deferred under OR-1. Owner: the operator. Resolve it in the review of the PR. | deferred | open |
| D-15 | Which checkout a boot uses when the run uses no server from a checkout of the repo | The checkout that the operator typed, else the session's own repo root, when it is a checkout of the PR's repo. A failed preflight row on it does not stop the run: the scenarios that need its boot go under "Not run live", with the finding. When the repo's server maps to no checkout, a write through this boot needs the permission of D-3. Added in build: D-5 asks for a checkout at the PR head and does not say which one, and the session root is the one that preflight already falls back to. | user-delegated | intent |
| D-16 | What a typed start URL decides when a checkout of the repo also has a listener | The URL decides. Preflight finds what serves it. When a checkout of the repo serves it, directly or behind a proxy or a tunnel on this machine, that checkout is picked and checked. When no checkout serves it, the URL is the target, its SHA is not verified, and write scenarios need the permission of D-3. When such a URL is on this machine, a checkout of the repo that has a listener is still checked. A URL that another repo's checkout serves, such as a frontend that forwards to a backend, is the target only when no checkout of the repo has a listener and no declared target answers. Added in build: the start URL comes before a declared target, and no row says how it maps to the code under test. | user-delegated | intent |
| D-17 | How a boot on the real database relates to a server that the run uses | Both must use the same database. Before the boot writes anything or reads a result back, the run checks this with the first proof that it can get: a test row created through the server, a new record that both can read, or the same database host and port in the open connections. When the check fails or no proof is possible, the scenarios that write through the boot go under "Not run live", and read-back does not use the boot. Added in build: D-5 and D-6 let a boot write and do not say that the server must see the same rows. | user-delegated | intent |
| D-18 | When a local URL, or a URL that the repo names, counts as the running server | Only when the run can show that the repo's app answers there, also through another repo's listener. A typed start URL on this machine needs this too, unless a checkout of the repo serves it. A status code alone does not show it. When no URL counts and no checkout of the repo has a listener, no server runs, and D-5 applies. Added in build: another program can hold the port, and D-5 does not say how the run knows that a server runs. | user-delegated | intent |
| D-19 | What happens to a scenario that depends on an index the PR adds | When the database does not have the index, the scenario goes under "Not run live". The missing index is a defect only when the run uses a server at the PR head that creates its indexes when it starts. Added in build: D-6 forbids index creation and does not say what it does to these scenarios. | user-delegated | intent |

Options weighed:

- D-1: (a) replace every outside connection, then check the address — an old-record scenario that needs a real other service does not run live; (b) replace only the database, then check — a fake record can send a real email or event to people on staging; (c) No new mechanism: run the scenario as a repo test — loses a run outside the test runner, and puts a new file in the checkout, which preflight stops on. The operator chose (a) because it covers every real system, and one consumer's worker test works this way.
- D-2: (a) the throwaway database and the app on it — old-record scenarios can call real routes; (b) the throwaway database only — route checks on old records do not run live; (c) any process that the run starts — it also allows a second app on the real database. The operator chose (a) because a manual session can do it and the real database stays without an extra app.
- D-3: (a) the prompt or `qa-context.md` — a bare prompt leaves upstream scenarios not run; (b) `qa-context.md` only — without the file they never run; (c) the repo too — the run writes to a shared system through a guessed channel. The operator chose (a) because a permission needs a person who grants it.
- D-4: (a) the text directs the run — a narrow prompt can miss a defect; (b) the text only adds — no short run is possible. The operator chose (a) because a manual prompt works this way.
- D-5: (a) continue with what needs no server — preflight also checks the checkout that the boot uses; (b) No new mechanism: stop as today (`SKILL.md:88`) — loses the worker scenarios until a server runs that they do not need. The operator chose (a) because a manual session would not stop.
- D-6: (a) nothing that others share — the run turns index creation off in its script; (b) No new mechanism: the ticket's limits only — the boot can create the PR's indexes on a shared database before the merge. The operator chose (a) because it protects people who share the database.
- D-7: (a) the app's own writes are allowed — a test invite can reach a real inbox on staging; (b) they need a permission too — with a one-sentence prompt, invites and signed contracts do not run live. The operator chose (a) because the app's behavior is under test.
- D-8: (a) No new mechanism: the rule at `SKILL.md:73` covers more files — one more question on a PR that edits such a file; (b) use the PR's version with no question — a PR can change how it is tested. The operator chose (a) because the rule exists.
- D-9: (a) move it to the post-merge checks — nothing in the PR proves it; (b) keep it in "Done when" — the review reports it as unmet. The operator chose (a) because it needs a real run after the merge.
- D-15: (a) the typed checkout, else the session root, and a failed check blocks only its boot; (b) the same checkout, and a failed check stops the run before the list; (c) any clone or worktree found on the machine.
- D-16: (a) the start URL decides, and preflight maps it to a checkout, also through a local proxy, or to none; (b) the checkout with a listener decides, and the start URL is used only when there is none.
- D-17: (a) the first proof that the run can get, from a row written through the server to a comparison of the open connections, which does not show the database name; (b) only a row written through the server, which blocks the boot when the run cannot create one.
- D-18: (a) the run shows that the app answers; (b) any HTTP status counts, as for a declared target on another machine.
- D-19: (a) "Not run live" when the index is missing; (b) the boot creates the index, which D-6 forbids; (c) run it on the throwaway database, which the ticket keeps for old records.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | How the run knows that an in-process boot loads the PR's code | reversible-default-and-flag |

OR-1 default: the boot loads the source of the PR head, or a build that is newer than the last move of HEAD. When the run can show neither, the scenario goes under "Not run live". The intake chose this default, because it is the existing stale-build rule of preflight. Reversing it costs one sentence in the skill.

## Test intent

ACs: none — the ticket has no AC block, and its Expected items describe skill prose, which this repo does not test

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The prompt that the operator types | contract (D-4) |
| S-2 | Preflight list of values found in the repo | decided (D-10) |
| S-3 | Preflight with no running server | decided (D-5) |
| S-4 | The label "run on a throwaway database" | out-of-scope — the ticket's Expected 4 gives the exact text. |
| S-5 | "Not run live" entry for a boot outside the limits | decided (D-6) |
| S-6 | "Not run live" entry without an upstream permission | decided (D-3) |
| S-7 | Report of upstream writes that the app made | decided (D-7) |
| S-8 | Preflight question on a changed doc, skill or script | decided (D-8) |
| S-9 | The first report line, `qa-context:` | out-of-scope — it still names what the file does not declare. |
| S-10 | Privacy text and the qa-context guide | decided (D-11) |
| S-11 | Stored values shown in the report | decided (D-12) |

## Checks

- `bash scripts/check-frontmatter.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: no blockers, with 5 gaps for the operator. The interview resolved them. The implementability probe did not run, because the ticket has no AC block.

Split: not triggered. No epic label and one deliverable.

Explore: done. Read the shakedown skill, its docs and three earlier decision records. Read the boot, config and test setup of three consumer backends.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: 1 item moved to the post-merge checks as PM-1 (D-9)

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: boot-effects-trace opus 6 · throwaway-database-probe opus 6 · one-sentence-dry-run opus 6 · source-authority-map opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 2 · questions added 3 (D-5, D-6, D-7)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | boot-effects-trace | A consumer's entry file starts the app at import, so a script must import the root module instead (consumer entry file). | not material | not material — the run works this out in its own script |
| F-2 | boot-effects-trace | The usual boot without a listener starts the queue consumer of a worker module (consumer event library, startup hook). | new | became D-6 |
| F-3 | boot-effects-trace | Closing a worker that was never started hangs (consumer event library, close method). | not material | not material — the run ends its own script |
| F-4 | boot-effects-trace | A boot creates each collection and index that the schemas declare (consumer database module). | new | became D-6 |
| F-5 | boot-effects-trace | One consumer opens queue clients at import and inserts missing users at startup (consumer bootstrap file). | not material | not material — specific to one consumer, and D-6 covers it |
| F-6 | boot-effects-trace | A direct service call can publish to the shared event topic (consumer events module). | not material | not material — D-7 allows the app's own writes |
| F-7 | throwaway-database-probe | The in-memory database listens on loopback only and leaves its data directory after a hard exit (probe script). | not material | not material — D-2 already requires loopback and a stop |
| F-8 | throwaway-database-probe | The app's config loader replaces a loopback host with the host in `.env` (consumer config loader). | already-had | became D-1 |
| F-9 | throwaway-database-probe | In one consumer, a working directory with no `.env` does not isolate the boot (consumer config file). | already-had | already had — D-1 |
| F-10 | throwaway-database-probe | The test setups connect to the in-memory database without the app's own settings (consumer test helpers). | already-had | already had — D-1 |
| F-11 | throwaway-database-probe | A check after the boot can come too late, because model setup creates indexes (mongoose model code). | already-had | became D-1 |
| F-12 | throwaway-database-probe | What identifies the database from the connection side was not probed (denied probe). | not material | not material — it reports a probe that did not run |
| F-13 | one-sentence-dry-run | With no server, the run stops after the list although worker scenarios need no server (`SKILL.md:63`, `:88`, `:155`). | overturned (snapshot: "the run still stops after the list") | became D-5 |
| F-14 | one-sentence-dry-run | The plain worker boot polls the queue, and one API module starts an in-memory consumer (consumer modules). | new | became D-6 |
| F-15 | one-sentence-dry-run | Setting only the connection string does not isolate the boot (consumer config loader). | already-had | already had — D-1 |
| F-16 | one-sentence-dry-run | Hard rule 2 can block scenarios in which the app itself writes upstream (`SKILL.md:23`, `:67`). | new | became D-7 |
| F-17 | one-sentence-dry-run | Four lines in section 5 repeat the need for a declaration (`SKILL.md:160`, `:162`, `:165`, `:167`). | already-had | already had — D-10 |
| F-18 | one-sentence-dry-run | A boot made only to read can create the PR's indexes on the shared database (consumer database module). | new | became D-6 |
| F-19 | source-authority-map | The new source order reverses today's order for typed values (`SKILL.md:13`, `:14`, `:69`). | not material | not material — the ticket's Expected 1 sets the order |
| F-20 | source-authority-map | The ask-first rule does not cover repo files that a PR author can change (`SKILL.md:73`). | already-had | already had — D-8 |
| F-21 | source-authority-map | `qa-context.md` is a local, untracked file or absent in three consumers (`git check-ignore`). | not material | not material — it changes no rule |
| F-22 | source-authority-map | The change reverses rows of earlier shakedown records (`docs/plans/second-shift-1413-decisions.md`). | not material | not material — the new rows replace them |
| F-23 | source-authority-map | Sentences in the privacy text and the qa-context guide become false (`docs/privacy.md:14`). | already-had | already had — D-11 |
| F-24 | source-authority-map | A consumer doc calls a test helper safe, but the helper has no host check (consumer test helper). | already-had | already had — D-1 |
| F-25 | premortem | The old record is seeded on the shared database, because the run checks only the variable it set (consumer config loader). | already-had | already had — D-1 |
| F-26 | premortem | A worker boot takes messages from a shared queue although it opens no listener (consumer worker module). | new | became D-6 |
| F-27 | premortem | A one-sentence prompt with no server gives a list and no run (`SKILL.md:88`). | overturned (snapshot: "the run still stops after the list") | became D-5 |
| F-28 | premortem | Reading a consumer's config source can print credentials that are written in it (consumer config file). | new | became D-12 |
| F-29 | premortem | The throwaway service still uses the shared cache and real sibling services (consumer worker test). | already-had | became D-1 |
| F-30 | premortem | A read-back prints tokens that a record stores (consumer settings schema). | new | became D-12 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q-1 | How a throwaway boot is kept away from the app's real database and other real systems | open |
    | Q-2 | What hard rule 1 allows the run to start | open |
    | Q-3 | Which source can permit an upstream write, and a write on a target that maps to no checkout | open |
    | Q-4 | What free text in the operator's prompt does to the scenario list | open |
    | Q-5 | Whether the guard for a PR-changed `qa-context.md` covers repo docs, skills and scripts that the run finds | open |
    | Q-6 | Whether the "Done when" post-merge item moves to `## Post-merge checks` | open |
    | F-a | Rules that still need a declared boot or helper | SKILL.md lines 22, 56, 63, 65, 66, 160, 162, 165, 167, 169 name a declared source |
    | F-b | A server's URL with no `## Targets` | preflight step 2 already lists each listener with its port |
    | F-c | A target that maps to no checkout | it has no checkout to boot, so read-back uses another route |
    | F-d | Servers down | the ticket keeps the preflight server checks, so the run still stops after the list |
    | F-e | Docs that the change makes false | docs/privacy.md:14 and the qa-context section of docs/extension-points.md |
    | F-f | Consumers with an in-memory test database | three of three checked; all use mongodb-memory-server; each loads its `.env` itself, two by working directory |
    | F-g | A worker module starts the queue consumer on boot | one consumer's worker module does; its qa-context boots the handler module without it |
    | F-h | Tests | none; skill prose is not tested in this repo |

</details>
