# Decision record — #1607 Remove the bot identity: second-shift writes as the operator everywhere

Receipt: v6

## Summary

The lane stops using a GitHub App identity. It claims, commits, comments, posts its verdict and sets the review status through the operator's own `gh` and git login, under both trackers. The config key `tracker.bot` goes. A second ticket deletes the tools that then have no use.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Whether the bot goes | Yes, for every repo and both trackers. The lane posts only on behalf of the operator. The operator said: "we would be removing the \"bot\" (github app) -- and only post on behalf of the operator". | user-answered | intent |
| D-2 | Split | Two parts. This ticket is the first: the lane, the config key and their docs. The second ticket deletes `gh-bot.sh`, `bot-commit.sh`, `install-gh-bot.sh`, `claim-issue.sh` and their suites, and the lookups in intake and the design skills. Do not edit those files here. Leave line 21 (the list of shell tools) and the hook line of both `SECOND-SHIFT.md` copies to it too. | user-delegated | intent |
| D-3 | What works between the two parts | Everything. With no `tracker.bot` in the config, the remaining callers of the tools use plain `gh` and the repo's git identity. run: `SECOND_SHIFT_CONFIG=<this repo's config without tracker.bot> bash plugins/dev-pipeline/tools/gh-bot.sh --status` → `disabled`; `split.md` then takes plain `gh`, and `bot-commit.sh` commits as the repo default | codebase-derived | fact |
| D-4 | What a run does at launch with an old config | It ignores the old setting and says nothing. The run goes on and writes as the operator. This holds for `tracker.bot` in the committed config, whatever `enabled` says, and for `tracker.bot` in the per-engineer file: the check of that file in `run.sh` does not refuse those keys, and its message no longer offers them. Any other extra key there is still refused. Only config-lint, doctor and onboard report the old block (D-6). The operator chose "Ignore the old setting". | user-answered | intent |
| D-5 | `configVersion` | It stays 3. The key leaves the schema at a major release and gets a `Dead-key removal` section in `docs/migrations/v2-to-v3.md`. `reviewers.default` and `paths.pipelineStateDir` left the same way. | user-delegated | intent |
| D-6 | config-lint on an old config | It rejects `tracker.bot` by name, whatever its value, `null` and `{"enabled": false}` included. It rejects `tracker.bot` in the per-engineer file by name too, an empty object included, with one message. Both messages say that second-shift writes as your own `gh` and git login, that the block must be deleted, and name `docs/migrations/v2-to-v3.md`. Doctor and onboard show them, because they run config-lint. | user-delegated | intent |
| D-7 | Who counts as the lane | Only the account that `gh api user` names. The four filters lose their `Bot` arm: `lane_comments` and `verdict` in `run.sh`, `changed-lines.sh`, and `minimize-verdicts.sh`. When that account cannot be read, `run.sh` treats it as a failed tracker read: a launch under either tracker ends `env-tracker-unreadable` before the claim, and so does a run that loses the account after a review. In `changed-lines.sh` and `minimize-verdicts.sh` no comment counts then, as today on a repo without a bot. Changed in build: a run with a GitHub App token claimed the ticket, paid for its sessions and discarded its own verdict. | user-delegated | intent |
| D-8 | How the four filters work with one shared account | A comment that the operator writes by hand counts when it has the exact form of a lane comment. A claim needs the whole marker line and a `run_id` line. A verdict needs its two first lines, the current head and the time window. With the bot on, the operator's own comments never counted. run: `bash plugins/dev-pipeline/tools/gh-bot.sh api user` → `HTTP 403 Resource not accessible by integration`, so the filter had no account to compare | codebase-derived | fact |
| D-9 | Other places that could filter by author | None does. The unclaim workflow removes labels and reads no comment. The blind sessions' ticket text drops lane comments by their text. run: `grep -rnE 'user\.type\|user\.login' plugins --include=*.sh` → the four filters of D-7, and `post-pending-review.sh`, which reads the operator's own review | codebase-derived | fact |
| D-10 | Runs that began under the bot | The new version does not recognize their comments. A plain launch then ends `claimed-elsewhere`. `--resume` posts a new claim marker and goes on. Old verdicts of the bot stay expanded. The migration note says to let runs end before the update, or to use `--resume` after it. | user-delegated | intent |
| D-11 | The claim swap | `gh issue edit --add-label … --remove-label …` for every repo, as on repos without a bot today. `run.sh` no longer calls `claim-issue.sh`. The error text of `env-claim-failed` stays the one of that path. | user-delegated | intent |
| D-12 | The record commit and the build's commits | Plain `git commit`, under the repo's git identity. The build prompt loses its bot line and gets none in its place. | user-delegated | intent |
| D-13 | The `Co-Authored-By` line that `bot-commit.sh` added | No replacement. Claude Code tells its sessions to add their own line. The record commit, which the script makes, has none, as on repos without a bot today. | user-delegated | intent |
| D-14 | The type-check hook on lane commits | It now fires on the build's commits, because they are plain `git commit` calls. That is today's behavior on a repo without a bot. The migration note names it. This repo configures no type-check. run: `jq '.commands[].typecheck' .claude/second-shift.config.json` → `null` | codebase-derived | fact |
| D-15 | How the build posts a reply | The `build-reply` block in `run.sh` and `build/SKILL.md` says to post it with `gh pr comment <pr> --body-file <a file you wrote with Write>`. The separate line after the block, which named the resolved command, goes. Both copies stay equal. | user-delegated | intent |
| D-16 | Command rules of the sessions | The build and the review lose the grants for `bot-commit.sh` and the wrapper. The build keeps `Bash(gh pr comment*)`. The denial of `--edit-last` and `--delete-last` through `gh` stays for every session. It now protects the verdict and also the operator's own last comment. The second pair of denials, for a `$GH` other than `gh`, goes. | user-delegated | intent |
| D-17 | The review's texts | `review/SKILL.md` uses plain `gh` in each step that asked for the bot's status. The `review-later-round` block, in both copies, calls a lane verdict a comment by the operator account. The hint about the App's missing permission goes, in the skill and in `review_status`. The sentence "Never post it through `gh-bot.sh`" of step 9 goes too. | user-delegated | intent |
| D-18 | `BOT_OK` and `GH_READ` | Both variables go from `run.sh`, because only the bot made reads and writes differ. `$GH` stays, and `RUN_GH` still sets it. `lane-review.sh` of the replay kit stops setting the two. | user-delegated | intent |
| D-19 | Interface of `changed-lines.sh` | The optional variable `GH_READ` goes. All else stays. Inputs: `GH` (optional, default `gh`), `--repo` (optional), `--reviewed <40-hex sha>` (optional), `-C <worktree>`, the PR number, the head sha and the out file (required). Outputs: `reviewed: <sha>` on stdout and one `<path>:<first>-<last>` range per line in the out file. Errors: exit 3 when it is a full review, with the reason on stdout and no out file; exit 2 on wrong usage. | user-delegated | intent |
| D-20 | This repo's own config | The branch deletes the `tracker.bot` block. It must, because `committed-config-selftest.sh` runs config-lint on the config at HEAD. That suite then checks that the committed config has no `tracker.bot`; its check for the four app keys goes. | user-delegated | intent |
| D-21 | Whether that breaks this run's own review | No. The scheduler reads the config of the main checkout once, at launch. Its sessions get a copy of that reading. Its checks run with `SECOND_SHIFT_CONFIG` removed. run: `grep -nE '^if \[ -f "\$CONFIG" \]; then CONFIG_JSON\|^SEAM_SCRUB\|printf .*CONFIG_JSON" > "\$SCRATCH' plugins/dev-pipeline/skills/run/run.sh` → the one read, the scrub list with `SECOND_SHIFT_CONFIG`, and the copy | codebase-derived | fact |
| D-22 | The slug `env-bot` | It goes, because nothing can end with it. The migration note names it for wrappers that read slugs. Every other slug and exit code stays. | user-delegated | intent |
| D-23 | Onboard | It no longer offers a bot: question 5a and the paragraph on `tracker.bot.app` go. It says that the lane writes as the operator. `README.md` and `docs/onboarding.md` lose the same offer. | user-delegated | intent |
| D-24 | The migration note | A `Dead-key removal — tracker.bot` section in `docs/migrations/v2-to-v3.md`, and its name in the list of `docs/migrations/README.md`. It holds: what changes; the two config blocks to delete, with a before and an after; the wrapper script, the private key and the exported wrapper variable to delete by hand; the two cache files `second-shift-bot-user-id` and `second-shift-bot-user-name` in the git directory. It holds also D-10, D-14 and D-22; that a run with an old config goes on as the operator and does not say so (D-4); that a second engineer needs `--resume` to take over a run; and that `gh` must be logged in as a user, not as an App. It says to uninstall the App only when nothing else uses it. | user-delegated | intent |
| D-25 | The App in this repo | It stays installed. The release workflows use the same App. run: `gh pr view 1568 --json author` → `app/second-shift-app`; `gh api repos/manoldonev/second-shift/issues/1573/comments` → verdicts by `second-shift-app[bot]` | codebase-derived | fact |
| D-26 | `tracker.writes` | Not touched. It only decides whether sessions get the Atlassian write tools. run: `grep -n TRACKER_WRITES plugins/dev-pipeline/skills/run/run.sh` → the config read, the denied Atlassian tools, one jira prompt line and one log line | codebase-derived | fact |
| D-27 | Test cases that change or go | Only cases about the bot. `run-bot-local-selftest.sh` goes, with its baseline row. In `run-claim-selftest.sh` u2, u5b, v1 and v4. In `run-verdict-selftest.sh` cs7, cs8, mv5 and the App half of cs5. In `run-rows-selftest.sh` the Bot case of B10. In `run-selftest.sh` the reply line of b3. The Bot authors in the suites of `minimize-verdicts.sh`, `changed-lines.sh` and `post-review-status.sh`. In `config-lint-selftest.sh` the bot rows, their fixtures and the local-file rows. In `config-schema-parity-selftest.sh` the app-key exception. The App cases of `committed-config-selftest.sh`. In `config-diff-guard-selftest.sh` the nested leaf case moves from `tracker.bot.app.installationId` to `design.liveRender.readyProbe`, one level less deep, because no live key is a scalar at the old depth and onboard's diff guard now lists `tracker.bot` as retired, like the other removed keys. Changed in build: the diff guard still protected `tracker.bot`, which config-lint rejects. | user-delegated | intent |
| D-28 | What those cases must still prove | The proofs that are not about the bot stay, moved to plain `gh`: the build is granted its reply and no other write, the two denials, the text of a failed label swap, and that a stranger's comment does not count. v4 and the Bot case of B10 turn around: a Bot's marker or verdict does not count. | user-delegated | intent |
| D-29 | `.claude/second-shift/review-context.md` | Not in this PR. Its three lines on the bot (trust of a Bot's marker with `env-bot`, the three-step claim swap, the suite of `claim-issue.sh`) are out of date after the merge. A lane build cannot edit that directory. The operator's session corrects them by hand after the merge. The review does not hold this diff to those three lines. | user-delegated | intent |
| D-30 | PR title and trailers | `feat(dev-pipeline)!: the lane writes as the operator, and tracker.bot is gone`. The body has a `BREAKING CHANGE:` line and a `Changelog:` trailer with a `Migration:` line that names the note. No version file and no `CHANGELOG.md` changes. | user-delegated | intent |
| D-31 | Exemption of AC-5 | Exempt. It is only documentation. The operator gave wording-only exemptions to the agent for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-32 | #1408 | It stays open. This ticket closes only one part of it: another Bot on the repo no longer passes the filter. The build can still post a comment in the form of a verdict. | user-delegated | intent |
| D-33 | Order with other work | The build starts after #1603, #1585 and #1584 are merged, and after the release PR of v19.17.0. The second part, #1611 and #1608 come later. | user-delegated | intent |
| D-34 | The tracker READMEs under `plugins/dev-pipeline/tools/tracker/` | This ticket removes their text on the config key: the example with `tracker.bot`, the advice to configure a bot, and the claim that the lane swaps labels with `claim-issue.sh`. Their descriptions of the tools that still exist wait for the second part. | user-delegated | intent |

Options weighed:

- D-1: (a) remove it — only viable option. The operator had already decided it.
- D-2: (a) two parts, the lane first — the second part finds tools that nothing in the lane uses, and each part leaves a working product; (b) one PR — about 70 files, and a past build with 37 files took 97 of its 120 minutes; (c) the callers outside the lane first — a part that is nearly only prose, and this repo's lane keeps the bot longer. The agent chose (a) because it is the smallest first part that ends the bot.
- D-4: (a) stop before the claim, with the migration step in the message — nobody changes author without knowing; (b) warn and run as the operator — one log line shows the change; (c) No new mechanism: ignore the setting — the way other dead keys work at launch. The agent recommended (a). The operator chose (c).
- D-5: (a) stay at 3 — only repos with the key must edit their config; (b) 4 — every consumer's runs stop until they edit the version, also with no bot. No new mechanism: (a) uses the present rule for a key with no reader. The agent chose (a) because `docs/migrations/README.md` states it.
- D-6: (a) reject by name — the rule for every removed key; (b) reject as an unknown key — it does not say what happened. The agent chose (a) because the rule asks for it.
- D-7: (a) only the operator's account — the filter says what the lane is, and another Bot cannot pass; (b) keep the `Bot` arm — no code change, and runs of the old bot are still recognized, but an arm with no writer stays for good. The agent chose (a) because the arm existed only for the bot, and `--resume` covers the change-over. For an account that cannot be read: (c) no comment counts — the run pays for a review and discards its verdict; (d) the present `env-tracker-unreadable` refusal, before the claim and at each read — an App login must change to a user login first. The build chose (d) because it spends nothing on a run that cannot finish.
- D-10: (a) `--resume` and a note — no code; (b) recognize the old comments for a time — code that a later ticket must remove. The agent chose (a) because few runs are open at the change-over.
- D-11: (a) No new mechanism: the present path of repos without a bot — one call to `gh`; (b) keep `claim-issue.sh` with plain `gh` — it checks the added label before it removes the queue label, but it is a second path to keep. The agent chose (a) because consumers already run on it.
- D-12: (a) plain `git commit` — what repos without a bot do; (b) keep a wrapper script — one more tool with no job. The agent chose (a) because it is the smallest.
- D-13: (a) no replacement — the sessions' own line remains; (b) add the line in `run.sh` — new behavior that nobody asked for. The agent chose (a) because consumers already live with it.
- D-15: (a) one sentence in the shared block — one place says it; (b) keep the extra line of the scheduler — it says the same thing twice. The agent chose (a) because the command is now always the same.
- D-16: (a) keep the two denials for `gh` — the operator's own words are now the last comment; (b) drop them with the bot — a build could then rewrite an operator's comment. The agent chose (a) because the risk grows with a shared account.
- D-17: (a) plain `gh` in each step — the skill gets shorter; (b) keep the conditional sentences — they ask for a status that has one answer. The agent chose (a) because AC-1 asks for it.
- D-18: (a) remove both — no dead variable stays; (b) keep `GH_READ` — a smaller diff, and an open PR uses it, but the name then means nothing. The agent chose (a) because the change itself orphans it.
- D-19: (a) drop the variable — its two callers change here; (b) keep it — a parameter with no use. The agent chose (a) for the same reason as D-18.
- D-20: (a) in this PR — config-lint of the branch rejects the key; (b) in a PR before it — one more PR for one block. The agent chose (a) because D-21 shows that it is safe.
- D-22: (a) remove the slug — nothing ends with it; (b) use it for the old config — a slug that names a thing that is gone. The agent chose (a) because `env-*` slugs share one exit code.
- D-23: (a) remove the offer — onboard's own lint would reject its result; (b) leave it to the second part — onboard would write a config that fails. The agent chose (a) because (b) is broken.
- D-24: (a) a section in the present note — the place config-lint names; (b) a new file — the file name follows `configVersion`, which does not change. The agent chose (a) because it is the rule.
- D-27: (a) name the cases — the review can trace each one; (b) leave it to the build — the review finds untraced changes. The agent chose (a) because an untraced expectation is a blocker. For the diff guard's case: (c) move it to a live nested key — the walk stays proved, and the new `tracker.bot` case still reaches the old depth in the retired list; (d) delete it — no case then proves a nested delta. The build chose (c) because it loses no proof.
- D-28: (a) keep the other proofs — no cover is lost; (b) delete the cases whole — the grant and denial proofs of v1 go with them. The agent chose (a) because AC-4 needs them.
- D-29: (a) by hand after the merge — the hook of the lane denies the path; (b) by hand before the build — the lines would then be wrong for the code that is there. The agent chose (a) because it is the only order that is true at each step.
- D-30: (a) `feat` with the breaking mark — a config key goes; (b) `chore` with the mark — the same version step, but the repo asks for the honest verb. The agent chose (a) because the removal of `reviewers.default` had this form.
- D-31: (a) exempt — honest, and the review reads the text; (b) a selftest that greps the note — the repo forbids it. The agent chose (a) because of the operator's delegation.
- D-32: (a) leave it — its readers need a decision of their own; (b) solve it here — more scope in a full build. The agent chose (a) because the ticket only asks to look at it.
- D-33: (a) build after the three — no conflict in `run.sh`, the review skill and the testing doc; (b) build now — shared files conflict. The agent chose (a) because the calling session set that order.
- D-34: (a) the config text here, the tool text later — no README shows a config that config-lint rejects; (b) all of it later — the READMEs are wrong between the two parts. The agent chose (a) because each part must be true on its own.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: the config schema has no `tracker.bot` key, and this repo's committed config does not carry it and passes config-lint
AC-2: a run claims, commits its record, comments, posts the verdict and sets the status through the operator's `gh` and git identity; a claim marker or a verdict that a Bot account wrote does not count
AC-3: config-lint rejects a config with `tracker.bot` and a per-engineer file with `tracker.bot.app`, each by name and with the migration step; a run launched with `tracker.bot` enabled in the committed config and `tracker.bot.app` in the per-engineer file goes on as the operator, while another extra key in the per-engineer file is still refused
AC-4: the round-2 build prompt names `gh pr comment <pr> --body-file <file>` as the way to reply and names no wrapper; the build's allowlist grants that command and has no wrapper entry; both sessions are denied `--edit-last` and `--delete-last`
AC-5: exempt — documentation only; no model-free test proves it (D-31)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | config-lint, doctor and onboard messages for an old config | decided (D-6) |
| S-2 | Launch of a run with an old config | decided (D-4) |
| S-3 | Author of comments, verdicts, status and commits | decided (D-7) |
| S-4 | A ticket that a bot run claimed | decided (D-10) |
| S-5 | Command line and environment of `changed-lines.sh` | contract (D-19) |
| S-6 | Terminal slugs of `run.sh` | decided (D-22) |
| S-7 | Onboard's questions | decided (D-23) |
| S-8 | The migration note | decided (D-24) |
| S-9 | Intake and the design skills | out-of-scope — the second part changes them, and D-3 shows that they work until then. |
| S-10 | The release workflows | out-of-scope — a release PR needs their App. |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash plugins/dev-pipeline/skills/run/run-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash plugins/dev-pipeline/skills/run/run-claim-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash plugins/dev-pipeline/skills/run/run-record-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh`
- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 /bin/bash plugins/dev-pipeline/skills/run/run-verdict-selftest.sh`
- `bash scripts/check-lockstep-pairs.sh`
- `bash scripts/check-dispatchers-and-readers.sh`

## Intake steps

Requirements: a written ticket, amended with the decisions and the split. spec-reviewer: two blockers, the per-engineer file and the old bot comments. D-4, D-6, D-7 and D-10 settle them. Its other findings are in D-11, D-13, D-14 and D-16. implementability-probe: one blocker, the launch with an old config, which D-4 settles. D-6 and D-34 take in its other points. The operator answered D-4. Each other new choice is delegated.

Split: split into two parts, in order. This receipt is for the first part, which keeps this ticket. The second part is #1613.

Explore: done. Read each reader of the bot in `run.sh`, the tools, the skills, the schema, config-lint and the docs. Ran config-lint and the tool status on this repo's config without the key. Ran the App's own `api user` call. Read the merge rules of this repo and the author of its release PR. Tried the lane's permission hook on the files under `.claude/`.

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
