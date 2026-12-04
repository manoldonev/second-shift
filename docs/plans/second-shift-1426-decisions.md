# Decision record — #1426 Shakedown blocks steps that a manual QA run does when a second app is involved

Receipt: v6

## Summary

`/review-toolkit:shakedown` can test a PR whose caller or callee is another repo's app. The change corrects six rules in `plugins/review-toolkit/skills/shakedown/SKILL.md`, and the sentences in two docs that become false. It is skill text only. #1425 changes the same file and merges first.

Open regions: OR-1, how the run proves that the calls reach the PR's server. The build replaced the default: see D-14.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which copy of the calling app's code a boot uses, when that app has no PR in the ticket | The copy on this machine: the checkout that its running server uses, else the one that the operator names. The report shows its commit and "not under test". | user-answered | intent |
| D-2 | How the run recognizes the ticket's own PRs | The ticket key is in the title, in the head branch, or on a closing line of the body, such as "Closes KEY". A key elsewhere in the body does not count. This covers lines 12, 94 and 95 of the skill. | user-answered | intent |
| D-3 | Which rule covers an existing record that one app changes through another app's API | It is a value in another system. The run may change it, records the old value and restores it at the end. Line 243 covers the rows that an app stores in its own database. | user-answered | intent |
| D-4 | Which scenarios a fake service takes out of the result | Only a scenario whose expected result is the behavior that the fake replaced. How the app reacts to a fake that fails counts. Departs from the ticket's Expected 2: it said "whose result the fake decides", which also drops the failure checks. | user-answered | intent |
| D-5 | How a fake and a direct read connection fit the rule of #1425 that a script uses only the app's own code | That rule names both as allowed: a fake that the script itself defines, and the read-only connection. The script still never loads the repo's test code. | user-answered | intent |
| D-6 | Whether the run also reads the second app's stored files | Yes, read-only, through that app's own config. The script never prints the storage credentials. Departs from the ticket's Expected 3: it named only the database, and this row adds the stored files. | user-answered | intent |
| D-7 | How the run knows that the read-only connection reaches the right database | The same-database check covers it when a server of that app runs. If the check fails, the run reads through the app's pages or API and says so. Departs from the ticket's Expected 3: it named no check, and this row adds one. | user-answered | intent |
| D-8 | How the run knows that the calling app calls the server with the PR's code | It proves this before it creates any test data. Without proof, those scenarios go under "Not run live", and the report says why. run: `sed -n 12,29p <a consumer's API client>` → a setting picks the local server or the deployed one. From: F-7, F-25. Departs from the ticket's Expected 1: it removed a comparison and put nothing in its place, and this row adds a check. | user-answered | intent |
| D-9 | A test row that another process can finish later with the real service | The plan of #1425 names the possible later message under "Effect on real data". The scenario runs. run: `sed -n 97,99p <a consumer's hand-off service>` → the next event sends what a failed call left. From: F-28 | user-answered | intent |
| D-10 | What the report says about a sibling app | Its branch and how far it is behind its main branch, besides a stale server or build. The run never stops for it. run: `grep -c "Build output" <three consumers' qa-context.md>` → 1, 0, 0: the existing checks find nothing for two of them. From: F-17, F-22, F-23, F-29. Departs from the ticket's Expected 5: it named only a stale sibling, and this row adds the branch line for each one. | user-answered | intent |
| D-11 | Which docs the change makes false | Two docs say that credentials load only through the consumer's helper or a boot. Lines 69, 81 and 232 of the skill say the same. run: `grep -ln "are read only by your own helper\|boot your app from a script" docs/*.md` → docs/privacy.md, docs/extension-points.md | codebase-derived | fact |
| D-12 | What "read-only" means for the connection | Read operations only, and no index creation. A connection that registers the app's models creates indexes unless that is turned off. run: `grep -n "options.autoIndex=true" <a consumer's mongoose>/lib/connection.js` → 1045. From: F-2, F-4 | codebase-derived | fact |
| D-13 | What "the same app" means in the same-database check | A server of the repo that the boot runs from. run: `sed -n 203p plugins/review-toolkit/skills/shakedown/SKILL.md` → "When the run uses a server of the repo" | codebase-derived | fact |
| D-14 | How the run proves D-8 | The script makes one call that only reads, and prints the URL that answered. The proof holds when that URL leads to the picked server, directly or through a proxy. From: F-24. Changed in build: the OR-1 default looked for an open connection to the server's port, which misses a closed or proxied connection and accepts another host on the same port. | user-delegated | intent |
| D-15 | What a boot of a sibling app with no PR in the ticket loads when its build is old | What its checkout holds, the old build included. The report names the old build. Added in build: the boot rule asked for a new build, and D-10 says that a sibling app never stops the run. | user-delegated | intent |
| D-16 | Whether a frontend and its backend are two apps under D-3 | No, they count as one app. Added in build: a browser test changes rows through the backend's API, so D-3 alone would let it change any existing row. | user-delegated | intent |

Options weighed:

- D-1: (a) the copy on this machine — unfinished work on that branch can affect a result; (b) only its main branch — the operator switches the checkout before each run, and a caller on an open branch cannot be tested; (c) no change to the rule — the main scenario stays under "Not run live". The operator chose (a) because line 123 already treats a running sibling app this way.
- D-2: (a) title, branch or closing line — a PR that names the ticket only in plain text is missed, and the operator gives its URL; (b) title or branch only — it misses a PR that has the key only on a closing line; (c) any mention, then a question — a session that cannot ask stops. The operator chose (a) because it finds both real PRs and drops the one that only mentions the ticket.
- D-3: (a) change and restore — a run that crashes can leave a changed value; (b) never change it — checks that need an existing record do not run. The operator chose (a) because the main path runs, as in #1425 D-4.
- D-4: (a) only what the fake replaced — a fake can fail differently from the real service; (b) everything that uses the fake — failure checks never count. The operator chose (a) because the rule for local stubs is the same.
- D-5: (a) allow exactly these two — scripts hold slightly more code that is not the app's; (b) fakes only on a throwaway database — repos without one lose the failure checks; (c) keep the rule as it is — items 2 and 3 of the ticket are dropped. The operator chose (a) because the ticket needs both, and the wipe check still reads each script.
- D-6: (a) also the stored files — the script loads the storage credentials too; (b) the database only — the run cannot confirm that a file is there. The operator chose (a) because a real scenario checks that a file exists.
- D-7: (a) the same check — one extra read for each run; (b) no check — a wrong database can produce a false defect. The operator chose (a) because a false defect costs the author time.
- D-8: (a) check first — one short check for each run; (b) only report the address — the operator learns at the end that the tests do not count; (c) No new mechanism: the same-database check (`SKILL.md:203`) — loses the proof, because it cannot see which server the app calls. The operator chose (a) because a pass must come from the PR's code.
- D-9: (a) say it in the plan — the message can reach the test recipient after the run; (b) only on a throwaway database — repos without one lose these checks; (c) name it afterwards — the operator learns too late. The operator chose (a) because the plan already lists the effects for approval.
- D-10: (a) also the branch and how far behind — one more line for each sibling app; (b) only the existing checks — no warning for an app that declares no build file. The operator chose (a) because a result can come from older or unmerged code.
- D-14: (a) the URL that answered the call — the script must read it from the client's call; (b) the open connections of the script's process, the OR-1 default — it rejects calls that reach the server and accepts calls that do not; (c) the address in the calling app's settings — a config loader can replace it. The build chose (a) because it names the server that the call reached.
- D-15: (a) the old build, named in the report; (b) the scenario goes under "Not run live".
- D-16: (a) one app; (b) two apps, so a browser test may change an existing row and restore it.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | How the run proves that the calling app's calls reach the PR's server | reversible-default-and-flag |

OR-1 default: the script makes one call that only reads, and the run then looks for an open connection from the script's process to the server's port. The intake chose this default, because an idle app shows no such connection. Reversing it costs one sentence in the skill. The build replaced this default: see D-14.

## Test intent

ACs: none — the ticket has no AC block, and its Expected items describe skill prose, which this repo does not test

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The PRs that preflight finds for a ticket key | decided (D-2) |
| S-2 | Report line for the calling app's code | decided (D-1) |
| S-3 | "Not run live" entry without proof of the server | decided (D-8) |
| S-4 | "Not run live" entry because of a fake | decided (D-4) |
| S-5 | The plan's line on a later message | decided (D-9) |
| S-6 | Report line for a sibling app | decided (D-10) |
| S-7 | Read-back when the database check fails | decided (D-7) |
| S-8 | The list of replaced services in the report | out-of-scope — the ticket's Expected 2 states it. |
| S-9 | The two docs on credentials | decided (D-11) |

## Checks

- `bash scripts/check-frontmatter.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with no blockers and 9 gaps. The interview and the code resolved them. The implementability probe did not run, because the ticket has no AC block.

Split: not triggered. No epic label and one deliverable.

Explore: done. Read the shakedown skill, its docs, three earlier decision records, the record of #1425 and the QA files of three consumer repos.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC. The ticket already has PM-1.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: consumer-code-mechanics opus 6 · literal-executor opus 6 · standing-rules-and-record opus 6 · observable-signals opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 3 (D-8, D-9, D-10)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | consumer-code-mechanics | One app's config falls back to a hosted database when a variable is missing (a consumer's `config.js:825`). | already-had | already had — D-7 |
| F-2 | consumer-code-mechanics | That app has no read-only connection mode (a consumer's `dbConnection.ts`). | new | became D-12 |
| F-3 | consumer-code-mechanics | That app stores its files in object storage, with their own credentials. | already-had | already had — D-6 |
| F-4 | consumer-code-mechanics | A connection that registers the app's models creates indexes (mongoose `connection.js:1045`). | new | became D-12 |
| F-5 | consumer-code-mechanics | A script can replace one service of the calling app in its own process. | not material | not material — it confirms that Expected 2 is possible |
| F-6 | consumer-code-mechanics | A fake that fails makes the app store a real failure state. | already-had | already had — D-4 |
| F-7 | literal-executor | Nothing ties the calling app's boot to the server under test (a consumer's API client). | new | became D-8 |
| F-8 | literal-executor | The skill does not say which checkout the calling app boots from (`SKILL.md:125`). | already-had | already had — D-1 |
| F-9 | literal-executor | Expected 2 can drop the failure paths that it restores. | already-had | already had — D-4 |
| F-10 | literal-executor | Expected 3 does not name the stored files or a database check. | already-had | already had — D-6, D-7 |
| F-11 | literal-executor | The rule for one existing record depends on which app counts as "the app". | already-had | already had — D-3 |
| F-12 | literal-executor | Preflight can miss a repo that only a sibling's QA file names (`SKILL.md:95`). | not material | not material — an existing gap, reported to the operator |
| F-13 | standing-rules-and-record | Expected 1 narrows a rule that an earlier build wrote (`second-shift-1423-decisions.md:35`). | not material | not material — the ticket narrows it on purpose |
| F-14 | standing-rules-and-record | The operator replaced the same wording for local stubs (`second-shift-1418-decisions.md:23`). | already-had | already had — D-4 |
| F-15 | standing-rules-and-record | Expected 3 contradicts sentences in the skill and two docs. | already-had | already had — D-11 |
| F-16 | standing-rules-and-record | Three lines of the skill state the test for the ticket's PRs (`SKILL.md:12`, `:94`, `:95`). | already-had | already had — D-2 |
| F-17 | standing-rules-and-record | The stale rows stop a run, but the operator chose to use a sibling as it is. | new | became D-10 |
| F-18 | standing-rules-and-record | Lines 243 and 246 agree only if "row" means the app's own row. | already-had | already had — D-3 |
| F-19 | observable-signals | Two apps with different databases can share one cache host. | not material | not material — the check compares the database host |
| F-20 | observable-signals | The current PR search is wrong on 12 of 20 ticket and PR pairs. | already-had | already had — D-2 |
| F-21 | observable-signals | Neither the branch or title nor the closing line alone finds each PR. | already-had | already had — D-2 |
| F-22 | observable-signals | The stale rows check only one of three consumer repos (`SKILL.md:140`). | new | became D-10 |
| F-23 | observable-signals | Two of three running apps are on feature branches behind their main branch. | new | became D-10 |
| F-24 | observable-signals | An idle app shows no open connection to the app that it calls. | new | became D-14 |
| F-25 | premortem | The main scenario can pass on deployed code while the PR's server is idle. | new | became D-8 |
| F-26 | premortem | The read connection can reach a different database from the server's. | already-had | already had — D-7 |
| F-27 | premortem | The failure paths can still go under "Not run live". | already-had | already had — D-4 |
| F-28 | premortem | Another process can finish a faked failure with the real service (a consumer's hand-off service). | new | became D-9 |
| F-29 | premortem | A sibling on an old feature branch passes each stale check. | new | became D-10 |
| F-30 | premortem | The second app's stored files stay out of reach under Expected 3. | already-had | already had — D-6 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q-1 | Which checkout and which code a second app's boot loads | open. Lean: the checkout that its running server uses, with a fresh build. Its SHA is recorded as "not under test". |
    | Q-2 | How the run knows that a PR is the ticket's own work | open. Lean: the key is in the title, in the head branch, or on a closing line of the body. The search of step 1 changes, so every use of it changes. |
    | Q-3 | Which rows count as the app's own when two apps are involved | open. Lean: the rule follows the database that an app writes itself. A record that an app changes through another app's API is an upstream value. |
    | Q-4 | Which scenarios a fake service takes out of the result | open. Lean: only a scenario whose expected result is the behavior that the fake replaced. The app's reaction to a faked failure counts. |
    | Q-5 | How a fake and a direct read connection fit the rule of #1425 that a script uses only the app's own code | open. Lean: the script may define its own fake and open the read connection. It never loads the repo's test code. |
    | Q-6 | Whether the read of the second app covers its stored files | open. Lean: yes, read-only. |
    | Q-7 | How the run knows that the read connection reaches the database of the running server | open. Lean: the same-database check, when a server of that app runs. |
    | Q-8 | AC ids and test intent | open. Earlier shakedown tickets had no AC block, because the Expected items are skill text. |

    Facts held:

    - #1425 is not built. Its record is complete. Its D-4 keeps record-and-restore for values in other systems, and limits "only rows that the run created" to the app's own database.
    - #1425 section 2 says that a script on the real database uses only the app's own code and never loads the repo's test code.
    - The local-stub rule (SKILL.md line 236) takes out only a scenario whose expected result is the behavior that the stub replaced.
    - Line 123 says: use what a running sibling serves, record its SHA and mark it "not under test".
    - Line 125 defines a boot checkout only for a PR's repo. Line 199 asks for the source of the PR head or a fresh build.
    - In one consumer, an open PR of another ticket names this ticket only in a body sentence. Both real PRs have the key in the head branch and on a "Closes" line, and not in the title.
    - In one consumer, the second app stores its files in object storage, not in its database.
    - Docs that become false: the sentences on credentials in `docs/extension-points.md` and `docs/privacy.md`.

</details>
