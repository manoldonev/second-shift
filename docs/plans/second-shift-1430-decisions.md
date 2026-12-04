# Decision record — #1430 qa-context.md has no lint and no guided setup

Receipt: v6

## Summary

The heading lint also checks `qa-context.md`, and a normal doctor run shows what it finds. An admin can ask `/second-shift:onboard` to build or complete that file. At the end of a run, shakedown prints additions for the operator to paste. #1425, #1426, #1427 and #1429 are built first.

Open regions: OR-1, small details of the lint, onboarding and the printed additions. Default: as listed there.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | A heading in `qa-context.md` that is not one of the six sections | An error, because shakedown ignores that content. `.known-sections` still accepts an extra heading. An absent section is never a finding. Inputs: `.claude/second-shift/qa-context.md` (optional), `--preflight` (optional). Outputs: one line for each unknown heading and each empty section, with its name. Errors: exit 1 in `--preflight` when there is a finding; without `--preflight`, exit 0 and the same lines as warnings. | user-answered | intent |
| D-2 | Whether the lint checks the lines inside a section | No. It checks headings and empty sections only. | user-answered | intent |
| D-3 | Where doctor shows the findings | As warnings in a normal run, for all three context files. They never make doctor fail. In `review-context.md` and `intake-context.md`, only old heading names and empty sections warn. Their extra headings stay silent. | user-answered | intent |
| D-4 | What runs when an admin asks onboarding for `qa-context.md` | Only that part: read the repo, ask, write the file, run the lint. The config, the settings and the lockfile stay untouched. Onboarding never offers it by itself. | user-answered | intent |
| D-5 | What onboarding does when the file already exists | It adds missing sections, and missing lines in an existing section. It shows each addition first and never changes a line that is there. The one exception is a heading that the lint rejects: it offers to rename that heading, after a yes. run: `grep -cE "^(- )?Recipients:" <three consumers' qa-context.md>` → 0, 0, 0. From: F-29 | user-answered | intent |
| D-6 | How shakedown hands over its additions | It prints them in the report, for the operator to paste, and writes nothing. Departs from AC-3: the ticket said that shakedown writes them after a yes, and this row only prints them. | user-answered | intent |
| D-7 | Which values shakedown may propose | All but permissions. Organization and recipients are included. A value that differs per person goes in as `{env:NAME}`, and the report says what to add to `.env`. Departs from the ticket's Expected 3: it proposed every value that worked, and this row leaves permissions out. | user-answered | intent |
| D-8 | Tests for AC-2 and AC-3 | No test. Both describe what Claude does in skill text. The operator checks them after the merge, as PM-1. | user-answered | intent |
| D-9 | What onboarding may take from the repo | Only setup facts: sibling repos, server addresses, and how the app starts. It shows the source of each. It always asks for the organization, the recipients, the test record, the cleanup, and anything that reads or changes another system. run: `grep -n deleteOrganizationBySlug <a consumer's test teardown>` → 11: it deletes a whole organization. From: F-9. Departs from the ticket's Expected 2: it said "what it can from the repo", and this row limits that to setup facts. | user-answered | intent |
| D-10 | Which doc text the change makes false | One sentence says that no lint reads this file's headings and that onboarding writes no scaffold for it. run: `grep -n "No lint reads the headings of this file" docs/extension-points.md` → 317 | codebase-derived | fact |
| D-12 | How onboarding writes a value that differs per person | As `{env:NAME}`, with a note on what to add to `.env`. cited (convention): docs/extension-points.md:20 | codebase-derived | fact |
| D-11 | Small details of the lint, onboarding and the printed additions | Deferred under OR-1. Owner: the operator. Resolve it in the review of the PR. run: `grep -c "of the file that declares the target is present" plugins/review-toolkit/skills/shakedown/SKILL.md` → 1. From: F-18, F-24, F-27, F-28 | deferred | open |
| D-13 | Whether shakedown and onboarding say that a new `## Test data` section permits write scenarios on a server with no checkout | No. This replaces that line of the OR-1 default. Added in build: shakedown no longer has that rule, so the note would be false; only the yes to a test plan that names the server permits those writes (`plugins/review-toolkit/skills/shakedown/SKILL.md:179`). | user-delegated | intent |

Options weighed:

- D-1: (a) an error — a repo that wants an extra heading lists it in `.known-sections`; (b) No new mechanism: today's warning (`check-review-context-sections.sh:318`) — a file with a misspelled heading still passes. The operator chose (a) because shakedown ignores that content.
- D-2: (a) No new mechanism: headings only — a misspelled `Organisation:` costs one extra question in a run; (b) check the known labels — it flags free text in real files; (c) flag unfilled placeholders — real files contain text such as `/teams/<id>`. The operator chose (a). Asked again about a narrower check that flags no real file, the operator chose (a) again.
- D-3: (a) warnings in a normal run — a repo with an old heading in `review-context.md` sees a new warning; (b) warnings for `qa-context.md` only — the lint needs a new option; (c) No new mechanism: only `doctor --report` — its summary line does not name the heading. The operator chose (a) because few people run `--report`. Asked whether extra headings in the other two files also warn, the operator said no, because the docs allow them.
- D-4: (a) only the `qa-context.md` part — nothing else changes; (b) the full pass plus this part — the admin reviews config, settings and lockfile changes, and the pinned version can move. The operator chose (a) because the admin asked for one file.
- D-5: (a) add what is missing, lines included — each new line is shown first; (b) refuse, as the sibling tool does — an old file never gets help; (c) rewrite the whole file — it can lose notes that the team wrote. The operator chose (a) because the files that exist lack the new lines. For a wrong heading, the operator chose an offered rename over leaving it, because shakedown ignores the section until then.
- D-6: (a) write in the checkout under test — the next run's check must skip that file, and the edit can end up in the PR; (b) No new mechanism: print it only — the operator pastes the lines; (c) write in the main branch's checkout — a second checkout, and the next run on the PR branch does not see the lines. The operator chose (b).
- D-7: (a) all but permissions — later runs stop asking for the organization and the recipients; (b) permissions too — a permission typed for one test applies to every later run; (c) not organization or recipients — those stay a question in every run. The operator chose (a) because a one-run permission must not become permanent.
- D-8: (a) no test, the operator checks after the merge — the PR merges before the result is known; (b) a paid model eval — it needs a running test app. The operator chose (a) because the repo does not test skill text.
- D-9: (a) only setup facts — a few more questions for the admin; (b) everything it finds — the admin must spot a harmful line in a long draft. The operator chose (a) because a wrong cleanup line is later used on a real database.
- D-13: (a) leave the note out — nothing false is printed; (b) print it as the OR-1 default says — the admin reads about a permission that does not exist.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | Small details of the lint, onboarding and the printed additions | reversible-default-and-flag |

OR-1 default, chosen by the intake. Reversing any of these costs a sentence in a skill or a line in the lint:

- `doctor --report` does not list shakedown as "degraded" when `qa-context.md` lacks a section. The ticket says that a missing section is not a problem.
- A heading in another case, such as `## Test Data`, counts as unknown. The lint matches exactly, as today.
- Onboarding edits the file directly and then runs the lint with `--preflight`. There is no new script.
- A value helps later runs when a run of another PR in the same repo would need it too. A route, a parameter or a test row of this PR does not.
- When the checkout under test is a worktree without the file, shakedown compares its additions with the main checkout's file first.
- A new `## Test data` section also permits write scenarios on a server with no checkout. Shakedown and onboarding say so beside the line that adds the section.
- Shakedown prints its additions before the line about removing a local stub, which stays the last line of the report. It prints them also when it cannot ask.

## Test intent

ACs: AC-1 AC-2 AC-3

AC-1: the lint reports a heading in `qa-context.md` that is not one of the six sections, and a section with an empty body, by name
AC-2: exempt — skill text that tells Claude how to build the file, and PM-1 checks it (D-8)
AC-3: exempt — skill text that tells Claude what to print, and PM-1 checks it (D-8)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The lint's findings and exit code for `qa-context.md` | contract (D-1) |
| S-2 | The warnings in a normal doctor run | decided (D-3) |
| S-3 | Onboarding's questions for `qa-context.md` | decided (D-4) |
| S-4 | Additions to an existing `qa-context.md` | decided (D-5) |
| S-5 | Values that onboarding proposes from the repo | decided (D-9) |
| S-6 | The additions that shakedown prints | decided (D-6) |
| S-7 | The doc sentence about lint and scaffold | decided (D-10) |
| S-8 | The format of `qa-context.md` | out-of-scope — #1427 sets its lines, and this ticket adds none |

## Checks

- `bash plugins/second-shift/skills/doctor/tools/doctor-selftest.sh`

## Intake steps

Requirements: the ticket body as written. spec-reviewer: one blocker and twelve smaller points. The interview settled the blocker. implementability-probe: 3 guess-points. The operator answered two, and a doc rule settled one.

Split: not split. The three parts share the same section names, and onboarding needs the lint. codebase-explorer ran once.

Explore: done. Read the lint, its catalog, doctor, onboarding, the shakedown skill, and three real `qa-context.md` files.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no AC was moved. PM-1 was added to the ticket, on the operator's word, as the check of AC-2 and AC-3.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: lint-caller-trial opus 6 · admin-dry-run opus 6 · end-of-run-write-trace opus 6 · line-grammar-and-reuse opus 6 · premortem opus 6
Tally: rows added 2 · snapshot claims overturned 0 · questions added 1 (D-9)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | lint-caller-trial | Doctor calls the lint only in `--report`, which never names a heading (`doctor.sh:152`). | already-had | already had — D-3 |
| F-2 | lint-caller-trial | A misspelled heading passes `--preflight` with a warning (`onboard/SKILL.md:197`). | already-had | already had — D-1 |
| F-3 | lint-caller-trial | A missing optional section shows as a degraded reader (`check-review-context-sections.sh:255`). | already-had | already had — D-1 |
| F-4 | lint-caller-trial | The unfilled template passes the lint (`check-review-context-sections.sh:187`). | already-had | already had — D-2 |
| F-5 | lint-caller-trial | No selftest holds the catalog to the `qa-context.md` template (`check-review-context-sections-selftest.sh:174`). | not material | not material — the build sees it in the selftest |
| F-6 | lint-caller-trial | A repo with only `qa-context.md` reports clean (`check-review-context-sections.sh:75`). | already-had | already had — D-1 |
| F-7 | admin-dry-run | Onboarding has no path for one file and can move the pinned version (`onboard/SKILL.md:23`). | already-had | already had — D-4 |
| F-8 | admin-dry-run | A trial draft from the repo matched 17 of 63 real lines (`line-sort.tsv`). | not material | not material — F-9 carries the decision |
| F-9 | admin-dry-run | Some values found in the repo looked right and were harmful, such as an organization-wide cleanup (a consumer's test teardown, line 11). | new | became D-9 |
| F-10 | admin-dry-run | The scaffold tool writes only `review-context.md` (`scaffold-review-context.sh:42`). | already-had | already had — D-4 |
| F-11 | admin-dry-run | The lint passes a file with no real values (`check-review-context-sections.sh:187`). | already-had | already had — D-2 |
| F-12 | admin-dry-run | All three consumers already have the file, untracked and excluded by git (`git check-ignore`). | already-had | already had — D-5 |
| F-13 | end-of-run-write-trace | A write lands on the PR branch, and the next run stops or asks (`shakedown/SKILL.md:131`). | already-had | already had — D-6 |
| F-14 | end-of-run-write-trace | Git can replace an ignored copy without a message (`git help merge`). | already-had | already had — D-6 |
| F-15 | end-of-run-write-trace | The version that a run reads can differ from the file on disk (`shakedown/SKILL.md:88`). | already-had | already had — D-6 |
| F-16 | end-of-run-write-trace | No rule says which repo's file gets an addition (`shakedown/SKILL.md:61`). | already-had | already had — D-6 |
| F-17 | end-of-run-write-trace | A yes to the proposal meets the edit prompt of #1425 (its record, D-23). | already-had | already had — D-6 |
| F-18 | end-of-run-write-trace | A new `## Test data` section also permits write scenarios on a server with no checkout (`shakedown/SKILL.md:121`). | new | became D-11 |
| F-19 | line-grammar-and-reuse | The skill names 2 of the 14 line labels (`shakedown/SKILL.md`). | already-had | already had — D-2 |
| F-20 | line-grammar-and-reuse | The one real `Organization:` line is a sentence, not an id (a consumer's `qa-context.md:36`). | already-had | already had — D-2 |
| F-21 | line-grammar-and-reuse | A strict line check gives 20 flags on the three real files, and none is a mistake (`lint.py`). | already-had | already had — D-2 |
| F-22 | line-grammar-and-reuse | A narrow line check gives no flag on real files and catches 5 of 10 planted mistakes (`lint.py`). | already-had | already had — D-2 |
| F-23 | line-grammar-and-reuse | `## Test Data` in another case only warns (`check-review-context-sections.sh`). | already-had | already had — D-1 |
| F-24 | line-grammar-and-reuse | No rule says which values help later runs (`reuse.sh`). | new | became D-11 |
| F-25 | premortem | An admin reads "preflight OK" although shakedown ignores the section (`check-review-context-sections.sh:318`). | already-had | already had — D-1 |
| F-26 | premortem | A normal doctor run shows nothing about a broken file (`doctor.sh:153`). | already-had | already had — D-3 |
| F-27 | premortem | Most worktrees lack the git-excluded file (`git worktree list`). | new | became D-11 |
| F-28 | premortem | A saved line can grant a lasting write permission (`docs/extension-points.md:307`). | new | became D-11 |
| F-29 | premortem | The files that exist lack the new lines, and the sibling tool refuses to change a file (`scaffold-review-context.sh`, Guard 1). | already-had | became D-5 |
| F-30 | premortem | Onboarding could write real email addresses into a committed file (`docs/extension-points.md:20`). | already-had | already had — D-7 |

### Snapshot

    # Snapshot — #1430 (register before the fan-out pool)

    Operator's word: #1425, #1426, #1427 and #1429 are built before this ticket.

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | D-1 | A heading in qa-context.md that is not one of the six sections | open — recommend: an error in the lint's preflight, because shakedown ignores that content |
    | D-2 | Whether the lint reads the lines inside a section (Organization:, Recipients:) | open — recommend: no, headings and empty sections only |
    | D-3 | Where doctor reports the lint's findings | open — recommend: warnings in a normal doctor run |
    | D-4 | What runs when an admin asks onboarding for qa-context.md | open — recommend: only that part, no config pass |
    | D-5 | What happens when qa-context.md already exists | open — recommend: add missing sections, change no existing line |
    | D-6 | Where shakedown writes an accepted proposal, and what the next run's preflight does with it | open — recommend: in the checkout's own file, and preflight ignores that file's edit |
    | D-7 | Which values shakedown may propose, and how per-operator values are written | open — recommend: never a permission; per-operator values as {env:NAME} |
    | D-8 | Tests for AC-2 and AC-3, which are skill text | open — recommend: exempt, with a post-merge check |

    Facts held:

    - The lint skips a catalog row whose file column is not review-context.md or intake-context.md (check-review-context-sections.sh:108-111), and its "surface unused" exit ignores qa-context.md (:75): a probe with only qa-context.md and a misspelled heading printed "clean", rc 0.
    - An unknown heading only warns in preflight or verbose, with the text "fine if intentional" (:318). Shakedown never uses content under an unknown heading (SKILL.md:72).
    - A missing section counts toward "degraded readers" in the coverage line (:261-294). The ticket says a missing section is no problem.
    - Doctor calls the lint only in --report mode, and only for its coverage line (doctor.sh:152-153).
    - The unedited template passes a lint of headings, because its placeholders count as content (spec-reviewer probe). Real files legitimately contain <...> text, such as route parameters.
    - Three real qa-context.md files on this machine use only the six headings. Their lines are free-form, and all three are git-excluded.
    - shakedown preflight stops on untracked files and treats an edited tracked file as a local stub (SKILL.md:131-142).
    - #1425 D-23: the hook asks the operator before each edit of a project file. #1427 D-5: Organization: and Recipients: live under ## Test data; a missing line makes the run ask once.
    - Onboarding has a review-context scaffold (scaffold-review-context.sh) that refuses to overwrite an existing file; its target file name is fixed.
    - docs/extension-points.md:317 says that no lint reads this file's headings and onboarding writes no scaffold for it. Both become false.

</details>
