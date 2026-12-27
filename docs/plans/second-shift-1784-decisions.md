# Decision record — #1784 Onboarding: small gaps in the texts that two trials found

Receipt: v8

## Summary

Seven small text corrections in the onboard skill. #1771 corrected the other two items of the ticket, 2 and 3. No script changes. The build starts from a main that holds #1767 to #1771. Those tickets change the same pages first. So find each place by its text, not by a line number. When an earlier ticket corrected a place already, skip it and say so in the PR body.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How much text comes | The shortest correct wording for each item, one to three sentences. Join a new sentence to the present one where that is shorter. Change no other sentence. No script, no check, no test and no new question comes. | user-delegated | intent |
| D-2 | Item 1, the install line of a root `package.json` | The sentence on `npm install` covers each npm install line that the screen shows, the root line and the `js` lines. With npm and no lockfile beside that `package.json`, the command is `npm install`. | user-delegated | intent |
| D-3 | Whether item 1 is real | Yes. run: `npm ci --offline, in a folder with only a package.json` → npm error code EUSAGE, "can only install with an existing package-lock.json" | codebase-derived | fact |
| D-4 | Item 2, the session-start command | Nothing changes. #1771 made the consent file a short note that links to `docs/inventory.md`, and that page names the session-start command under "The hooks". The PR body says so. | user-delegated | intent |
| D-5 | Item 3, the consent file of a kept pin | Nothing changes. After #1771, Step 7 links a kept pin to the list that its own release ships. The PR body says so. | user-delegated | intent |
| D-6 | Whether the page that an older pin links to exists | Yes. run: `gh api "repos/manoldonev/second-shift/contents/plugins/second-shift/templates/consumer/SECOND-SHIFT.md?ref=v14.0.0" --jq .name` → `SECOND-SHIFT.md` | codebase-derived | fact |
| D-7 | Item 4, more than four questions | The questions stay one batch, asked together before the screen. The text says: AskUserQuestion takes at most four questions in one call, so ask the rest in the next call, in the order of the list. Each part of a two-part question counts as one question. A part that depends on an answer comes in a later call than that answer. The three places that say "batch" must not contradict this. | user-delegated | intent |
| D-8 | Item 5, pages that do not ship | One rule near the top of the skill covers every `docs/` page that the skill names. The rule says that the installed plugin does not hold these pages. It gives one `gh api` command with the page's path and `<ref>` of Step 2, for when the session needs a page. The two present commands stay as they are. | user-delegated | intent |
| D-9 | Whether that command works | Yes. run: `gh api "repos/manoldonev/second-shift/contents/docs/extension-points.md?ref=stable" --jq .content \| base64 --decode \| grep '^#.*Authoring'` → the three headings on the review, intake and qa contexts | codebase-derived | fact |
| D-10 | Item 6, the present personal prefix | When `.claude/second-shift.config.local.json` sets a prefix, the question shows it and recommends it in place of `<login>/`. The other option stays "keep the team's prefix". | user-delegated | intent |
| D-11 | Item 7, the queue label in the final message | The command prints the value of `tracker.labels.queue` from the config, or `ready-for-dev` when the config does not set it. The label question in Step 3 stays as it is, because it speaks of the configured names already. | user-delegated | intent |
| D-12 | Item 8, the tracker question | A `tracker.type` in the present config settles the tracker, also when detection says `ambiguous`. The session then asks nothing about it. | user-delegated | intent |
| D-13 | Whether item 8 is real | Yes. run: `sed -n '/^TRACKER="ambiguous"/,/^fi/p' plugins/second-shift/skills/onboard/tools/detect.sh` → `github` only when the origin is github.com and the Jira evidence is `[]`, and no line reads the present config | codebase-derived | fact |
| D-14 | Item 9, which lint checks the config of a kept pin | On a no to the change of a pinned ref, Step 5 uses the lint and its files fetched at `<ref>`, also when a newer lint is installed. It uses the fetch commands that Step 5 has already. Not covered: a pin before v15 keeps `model-tiering.md` in another plugin, so its lint can reject a tier name in `reviewers.modelOverrides`. A text for that costs more than the gap. | user-delegated | intent |
| D-15 | Item 9, what happens to the config changes | On that no, the session drops each change that only the newer lint or the migration page asks for, `configVersion` included. The copy of Step 0 has the old values. When the lint at the pin still rejects a key, the present loop of Step 5 applies. | user-delegated | intent |
| D-16 | Whether item 9 is real | Yes. run: `the config-lint.sh of v14.0.0 on a version 2 config, and on the same config with version 3 and no topology` → OK for the first, and "configVersion 3 is newer than this plugin understands" and "topology: required object" for the second | codebase-derived | fact |
| D-17 | Where the text of item 9 stands | In Step 2, in the paragraph on a repo with a pin. Step 5 gets at most a short pointer to it. | user-delegated | intent |
| D-18 | Other pages | `docs/onboarding.md`, the plugin's `README.md`, `docs/inventory.md` and `doctor` do not change. No sentence in them becomes false. | user-delegated | intent |
| D-19 | PR title and trailer | `fix(second-shift): onboarding handles a root without a lockfile, a kept pin and answers that the repo already has`. Not breaking, because no repo has to act. The `Changelog:` entry names the changes that a person sees, with `Migration: none.` | user-delegated | intent |

Options weighed:

- D-1: (a) the shortest wording — the skill stays small; (b) an explanation with each correction — the skill was made much shorter a day ago and grows again. The agent (user-delegated) chose (a) because the ticket asks for small text fixes.
- D-2: (a) one sentence for both lines — nothing is said twice; (b) a second sentence for the root — the same rule stands in two places. The agent (user-delegated) chose (a) because it is shorter.
- D-4: (a) leave it — the linked page names the command; (b) a sentence in the consent file too — one fact in two places. The agent (user-delegated) chose (a) because an earlier ticket corrected the place.
- D-5: (a) leave it — the link leads to the list of the pinned release; (b) take the whole template at the pin — a second rule for the same case. The agent (user-delegated) chose (a) because an earlier ticket corrected the place.
- D-7: (a) more calls in the order of the list — no question is lost; (b) fewer questions — it removes choices that the ticket does not name. The agent (user-delegated) chose (a) because the ticket asks how to split them.
- D-8: (a) one rule with one command — it covers each page, also one that a later edit names; (b) a command at each place — about ten more lines. The agent (user-delegated) chose (a) because it is shorter and leaves no page out.
- D-10: (a) recommend the present prefix — an accepted default changes nothing; (b) skip the question — the engineer cannot go back to the team's prefix there. The agent (user-delegated) chose (a) because it is the ticket's text.
- D-11: (a) the configured name with its default — the printed command works in each repo; (b) the literal name with a note — a reader copies the wrong label. The agent (user-delegated) chose (a) because it is the ticket's text.
- D-12: (a) the config settles it — no question on a known answer; (b) show the evidence and ask — it is what the trial found wrong. The agent (user-delegated) chose (a) because it is the ticket's text.
- D-14: (a) the lint at the pin — it is the lint that teammates on that pin have; (b) the installed lint — it can ask for keys that the pinned release rejects. The agent (user-delegated) chose (a) because it is the ticket's text.
- D-15: (a) drop these changes — a key that the pinned release still reads stays; (b) take back only what the lint at the pin rejects — an optional key that the pin still reads is lost, and no lint reports it. The agent (user-delegated) chose (a) because no value may get lost.
- D-17: (a) one place — a no has one meaning in one paragraph; (b) a condition in each step — more text. The agent (user-delegated) chose (a) because it is shorter.
- D-18: (a) leave them — the ticket names the skill and its templates; (b) repeat the corrections there — more copies of one fact. The agent (user-delegated) chose (a) because of the rule on surgical changes.
- D-19: (a) `fix` — the skill gives wrong answers in these cases today; (b) `docs` — it hides a change in what onboarding does. The agent (user-delegated) chose (a) because the repo asks for the honest verb.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. All changes are instruction text for a model. The repo allows no test that only looks for words in prose. The review reads the seven items against the diff, and items 2 and 3 against main.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The review screen of onboard, its install line | decided (D-2) |
| S-2 | The questions of onboard | decided (D-7, D-10, D-12) |
| S-3 | `.claude/SECOND-SHIFT.md` in a consumer repo | decided (D-4, D-5) |
| S-4 | The config of a repo that keeps its pin | decided (D-14, D-15) |
| S-5 | The final message of onboard | decided (D-11) |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with 1 blocker and 3 warnings. It found all nine gaps on main. D-4 settles the blocker, and D-5, D-7, D-14 and D-15 settle the warnings. No implementability-probe, because the ticket has no AC block.

Split: not split. Nine text corrections in two shipped files and this repo's copy of one, for one build session.

Explore: done. Read the onboard skill, the template, `detect.sh` and the receipts of #1767 to #1771 on main at `bd36f991`. Ran the lint of an older release, `npm ci` without a lockfile and both fetch commands.

Fan-out: failed, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge criterion

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
