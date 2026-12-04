# Decision record — #1427 Shakedown does not limit a run to one test organization or to known recipients

Receipt: v6

## Summary

`/review-toolkit:shakedown` uses one test organization in each app that it touches, and messages only people whom the operator allowed. The change adds the five rules of the ticket to `plugins/review-toolkit/skills/shakedown/SKILL.md`, and the docs say where a repo declares both. It is skill text only.

Open regions: OR-1, small details of the rules. Default: the stricter reading.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What keeps a run inside the one organization | The skill text holds the rule, and the plan of #1425 names the organization before the operator says yes. Nothing blocks a wrong organization, and the docs say so. | user-answered | intent |
| D-2 | A feature that needs the data of two or more organizations | It runs on a throwaway database with invented organizations. With none, the plan lists it under "What I won't test". Departs from the ticket's Expected 2: it gave only a made-up id for tenancy, and this row adds a throwaway database. | user-answered | intent |
| D-3 | Who may get a message when neither the prompt nor `qa-context.md` says so | The run asks once, together with the organization question, before the plan. With no answer it sends nothing, and the plan says so. Departs from the ticket's Expected 5: it named only two sources, and this row adds the answer. | user-answered | intent |
| D-4 | Which paid services need a test-mode check first | Only those that send something to people or charge money, such as signatures, invoices, payments and text messages. When test mode is off or cannot be confirmed, the scenario does not run. Departs from the ticket's Expected 5: it said "a paid service", and this row leaves out other paid calls. | user-answered | intent |
| D-5 | Where a repo declares the organization and the recipients | Two lines under `## Test data` in `qa-context.md`. Inputs: `Organization:` (optional), the id that the repo's own app uses, or `none` for an app without organizations; `Recipients:` (optional), the allowed addresses. Outputs: the run uses these values and names them in the plan. Errors: none — a missing line makes the run ask once. | user-answered | intent |
| D-6 | What happens when the app would also message someone who is not allowed | The run checks everyone whom the app would message, before the step that makes the app send. If one is not allowed, it tests with a fake service where it can. Otherwise the plan lists the scenario under "What I won't test". run: `sed -n 422,429p <a consumer's signature manager>` → the organization's own signer is added to each request. From: F-8, F-9, F-11, F-25, F-26. Departs from the ticket's Expected 5 and Order: they named no such case and only #1425, and this row adds the fake service of #1426. | user-answered | intent |
| D-7 | Which existing lines of the skill conflict with the organization rule | Line 84 takes an absent value from the repo, and line 206 reads the newest record on any route. Lines 41 to 44 list two exceptions to the source order, and line 232 sets no organization filter. run: `grep -ci "account\|organization\|origin" <a consumer's read-back helper>` → 0: the helper adds no organization filter. From: F-17, F-30 | codebase-derived | fact |
| D-8 | Which variable names the docs can show for a recipient | `QA_RECIPIENT_EMAIL`. The secret-name pattern of the skill refuses `QA_REP_EMAIL`, because it contains `pem` without the underscore. run: `printf qarepemail \| grep -oE "pem"` → pem. From: F-27 | codebase-derived | fact |
| D-9 | Small details of the rules | Deferred under OR-1. Owner: the operator. Resolve it in the review of the PR. run: `grep -c "^Organization:" <three consumers' qa-context.md>` → 1, 0, 0. From: F-15, F-21, F-28 | deferred | open |
| D-10 | Whether an email also needs the test-mode check of D-4 | No. An email goes only to allowed addresses, and the list of D-4 does not name it. Departs from the ticket's Expected 5: "For a paid service that sends something to people or charges money, it first checks that test mode is on." Added in build: D-4 also says "send something to people", and an email service without a test mode would then stop each email scenario. | user-delegated | intent |

Options weighed:

- D-1: (a) No new mechanism: the skill text and the plan of #1425 — loses a hard stop when Claude ignores the rule; (b) a hook that looks for other organization ids in scripts — it misses ids in variables and can block harmless scripts; (c) a guard inside the boot — code for each database and language, which each consumer maintains. The operator chose (a) because it matches the earlier answer on a guard and the ticket's own fallback.
- D-2: (a) a throwaway database — repos without one lose these checks; (b) a second test organization — a list of all customers still reads real data; (c) never test it — a PR about such a feature gets almost no test. The operator chose (a) because #1425 does the same for bulk changes.
- D-3: (a) ask once, with the organization — one question when nothing is declared; (b) the yes to the plan is enough — a real customer's address can slip through; (c) send nothing — the operator must start again to test emails. The operator chose (a) because the ticket already asks once for the organization.
- D-4: (a) only services that send or charge — other paid calls cost a little in each run; (b) every paid service — many have no test mode, so the main scenario of a PR would not run. The operator chose (a) because the rule is about what goes out to people.
- D-5: (a) two lines in `## Test data` — adding that section also permits write scenarios on a server with no checkout; (b) a new section — the skill and its docs must learn it, and one repo must move its line; (c) on each target — the same organization is written several times. The operator chose (a) because one consumer already writes it this way.
- D-6: (a) test without sending — the real delivery is not tested, and #1426 must merge first; (b) do not run that scenario — approval flows stay untested until the approvers are listed; (c) the yes allows colleagues — colleagues get test emails, and a customer can be taken for a colleague. The operator chose (a) because it adds nothing new and keeps the most coverage. No new mechanism: option (a) adds none, because #1426 provides the fake service.
- D-10: (a) no test-mode check for an email; (b) the same check as for a signature or an invoice.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | Small details of the organization and recipient rules | reversible-default-and-flag |

OR-1 default, chosen by the intake. Reversing any of these costs a sentence in the skill:

- When the operator gives no organization, the run reads and writes no organization data. Public routes and the throwaway database still run.
- One `Organization:` line covers each app that the run touches. When two files give different values, the run checks that they mean the same organization. When it cannot tell, it asks.
- The browser login and the seed record must belong to the organization. On a mismatch, the operator switches the login, as for roles today.
- A made-up id is used for reads, and for writes that the app must refuse. The run creates no row under a made-up id.
- An allowed recipient is an exact address, not a whole domain.

## Test intent

ACs: none — the ticket has no AC block, and its Expected items describe skill text, which this repo does not test

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `Organization:` and `Recipients:` in `qa-context.md` | contract (D-5) |
| S-2 | The question for the organization and the recipients | decided (D-3) |
| S-3 | The plan's line that names the organization | decided (D-1) |
| S-4 | Plan entries for scenarios with several organizations | decided (D-2) |
| S-5 | Plan entries for messages to people who are not allowed | decided (D-6) |
| S-6 | Plan entries when test mode is not confirmed | decided (D-4) |
| S-7 | The docs that say that only text enforces the rule | decided (D-1) |
| S-8 | Lint and guided setup for `qa-context.md` | out-of-scope — #1430 adds both |

## Checks

- `bash scripts/check-frontmatter.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with no blockers, 3 questions for the operator and 9 gaps. The interview and the code resolved them. The implementability probe did not run, because the ticket has no AC block.

Split: not triggered. No epic label and one deliverable. During the interview the operator asked for a lint and a setup for `qa-context.md`, and chose a separate ticket, #1430.

Explore: done. Read the shakedown skill, its docs, the records of #1425 and #1426, the heading lint, onboarding and the QA files of three consumer repos.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: enforcement-point-probe opus 6 · recipient-provenance opus 6 · organization-identity-across-apps opus 6 · literal-reader-replay opus 6 · premortem opus 6
Tally: rows added 4 · snapshot claims overturned 0 · questions added 1 (D-6)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | enforcement-point-probe | A wrong but non-empty organization id passes the app's own checks (a consumer's service base). | already-had | already had — D-1 |
| F-2 | enforcement-point-probe | A driver plugin can refuse most calls for another organization, but not all. | already-had | already had — D-1 |
| F-3 | enforcement-point-probe | Such a guard also refuses a legitimate read by public id. | already-had | already had — D-1 |
| F-4 | enforcement-point-probe | In a worker, the event sets the organization, not the script. | already-had | already had — D-1 |
| F-5 | enforcement-point-probe | A guard in the database driver does not see calls to a second app. | already-had | already had — D-1 |
| F-6 | enforcement-point-probe | It is open whether the rule covers the second app's records too. | already-had | already had — D-1 |
| F-7 | recipient-provenance | A run can read one proposal email's address just before the send. | not material | not material — it confirms that the check is possible |
| F-8 | recipient-provenance | One send can also email every approver and the sender. | new | became D-6 |
| F-9 | recipient-provenance | Saving billing details makes the app send a signature request later. | new | became D-6 |
| F-10 | recipient-provenance | Test mode is a setting of the organization, and one service defaults to live. | already-had | already had — D-4 |
| F-11 | recipient-provenance | An invoice email also goes to billing contacts and cc addresses from settings. | new | became D-6 |
| F-12 | recipient-provenance | One app can switch its emails off, and the other cannot. | not material | not material — the run does not change app settings |
| F-13 | organization-identity-across-apps | Three consumer QA files name the test organization in three ways. | already-had | already had — D-5 |
| F-14 | organization-identity-across-apps | The apps use an id and a slug for the same organization. | not material | not material — part of D-9 |
| F-15 | organization-identity-across-apps | A create under a made-up id leaves a row in the shared database. | new | became D-9 |
| F-16 | organization-identity-across-apps | The second app refuses an unknown organization with a 404. | not material | not material — a tenancy scenario expects a refusal |
| F-17 | organization-identity-across-apps | The read-back helper adds no organization filter (a consumer's helper). | new | became D-7 |
| F-18 | organization-identity-across-apps | The skill can take an absent organization value from the repo (`SKILL.md:84`). | already-had | already had — D-7 |
| F-19 | literal-reader-replay | Declaring the values under `## Test data` also gives a write permission (`SKILL.md:121`). | already-had | already had — D-5 |
| F-20 | literal-reader-replay | The source order has no exception for the organization (`SKILL.md:41`). | already-had | already had — D-7 |
| F-21 | literal-reader-replay | Two QA files can give two different organizations (`SKILL.md:61`). | new | became D-9 |
| F-22 | literal-reader-replay | The same-database check reads the newest record of any organization (`SKILL.md:206`). | already-had | already had — D-7 |
| F-23 | literal-reader-replay | Rule 5 has no action when no address is given. | already-had | already had — D-3 |
| F-24 | literal-reader-replay | Rule 3 overlaps with #1425, and rules 1 to 3 do not mention the throwaway database. | already-had | already had — D-2 |
| F-25 | premortem | Approvers get an email that a check of the record does not see. | new | became D-6 |
| F-26 | premortem | A signature request names a second signer from the organization's settings. | new | became D-6 |
| F-27 | premortem | The secret-name check refuses a variable such as `QA_REP_EMAIL` (`SKILL.md:66`). | new | became D-8 |
| F-28 | premortem | Only one of three consumer QA files has an `Organization:` line. | new | became D-9 |
| F-29 | premortem | #1425 adds no guard that could enforce the rule. | already-had | already had — D-1 |
| F-30 | premortem | Other customers' rows can enter the session through the read-back helper. | new | became D-7 |

### Snapshot

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | Q-1 | What enforces the one-organization rule | open. Lean: the skill text, plus the plan of #1425, which names the organization. The operator turned down a guard in the database driver twice. |
    | Q-2 | A scenario that needs data of two or more organizations | open. Lean: the throwaway database, else "What I won't test", as #1425 does for bulk changes. |
    | Q-3 | Where an allowed recipient comes from when neither the prompt nor qa-context.md gives one | open. Lean: the run asks once, together with the organization. The yes to the plan does not add an address. |
    | Q-4 | Which services the test-mode check covers | open. Lean: a service that sends a message, a signature request or an invoice, or that charges a customer. Not each metered API. |
    | Q-5 | Where qa-context.md declares the organization and the recipients | open. Lean: two lines in `## Test data`. |
    | Q-6 | Small details: a declined organization question, the organization of the browser login and of the seed record, the same-database check, cc addresses | open. Lean: the stricter reading of each. |

    Facts held:

    - #1425 is being built. Its record says that there is no guard in the database driver, and that a session that cannot ask changes nothing and boots nothing.
    - #1425 shows a plan with "Effect on real data" and asks Start? in a dialog. Its yes permits what the plan names.
    - #1426 is queued, changes the same file, and adds reads of a second app's database and fakes for named services.
    - One consumer's qa-context.md already has an `Organization:` line under `## Test data`. Another names the test organization on its `Seed record:` line. A third names it in a target's URL.
    - Content under an H2 heading that is not one of the six is not used (SKILL.md line 72).
    - SKILL.md line 121 lets the presence of `## Test data` permit write scenarios on a target that maps to no checkout.
    - SKILL.md line 84 lets an absent `.env` variable take a value that the repo names. For the organization, the ticket forbids that.
    - SKILL.md line 206 reads the newest record on any route, which can belong to another customer.
    - A consumer's in-process boot sets the organization in the script itself. A consumer's tenancy check already uses a made-up account id.
    - The ticket has no AC block. Earlier shakedown tickets with only skill text had none either.

</details>
