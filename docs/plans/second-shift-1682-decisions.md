# Decision record — #1682 Installing dev-pipeline also installs the plugins it needs

Receipt: v7

## Summary

`dev-pipeline` declares `review-toolkit` and `intake-toolkit` in its manifest, and `intake-toolkit` declares `review-toolkit`. Claude Code then installs all three with one command. Onboard, the README, the docs and the consent note show the shorter install. The lockfile and the session-start check behave as today. `doctor` changes one line (D-15).

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `ticket-sourced` = the operator decided in a linked ticket comment.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which plugins declare what | `dev-pipeline` declares `review-toolkit` and `intake-toolkit`. `intake-toolkit` declares `review-toolkit`. The five plugins stay. The other three declare nothing. https://github.com/manoldonev/second-shift/issues/1615#issuecomment-8036723962 | ticket-sourced | intent |
| D-2 | The form of the field | `"dependencies": ["review-toolkit", "intake-toolkit"]` in the `plugin.json` of `dev-pipeline`, and `"dependencies": ["review-toolkit"]` in the one of `intake-toolkit`. Bare names, with no marketplace and no version range. `marketplace.json` does not change. No `version` field changes. | user-delegated | intent |
| D-3 | What a bare name means | The plugin of that name in the same marketplace. run: `curl -sL https://code.claude.com/docs/en/plugins/dependencies.md \| grep "same marketplace"` → "Claude Code looks it up in the same marketplace as the declaring plugin unless you set `marketplace`" | codebase-derived | fact |
| D-4 | Whether the manifests stay valid | Yes. In a scratch copy with both fields, the manifests pass. run: `claude plugin validate plugins/dev-pipeline` → "Validation passed", the same for `plugins/intake-toolkit`, Claude Code 2.1.358 | codebase-derived | fact |
| D-5 | A machine that already has all the plugins | By the docs it sees no change, because only a missing plugin is installed. Nobody has run it with the real plugins. PM-2 checks it. run: `curl -sL https://code.claude.com/docs/en/plugins/dependencies.md \| grep "also install a missing"` → "these operations also install a missing declared dependency" | codebase-derived | fact |
| D-6 | Auto-update and the `github` source type | By the docs, auto-update installs a missing declared plugin, from Claude Code 2.1.319 on. The docs name no limit for `github`. That it works there is an inference from the git marketplace that was tested. PM-1 and PM-2 check it. run: `curl -sL https://code.claude.com/docs/en/plugins/dependencies.md \| grep "Auto-update of the"` → "Auto-update of the dependent plugin's marketplace" | codebase-derived | fact |
| D-7 | Which install lines onboard leaves out | Step 8 leaves out a plugin only when another line that it prints brings that plugin in. A `dev-pipeline` line covers `review-toolkit` and `intake-toolkit`. An `intake-toolkit` line covers `review-toolkit`. When `dev-pipeline` is installed and a toolkit is missing, that toolkit keeps its own line. | user-delegated | intent |
| D-8 | What onboard says about a line that it leaves out | One line for each: `<p>: installed with <the plugin that brings it in>`. Step 8 already forbids a silent skip. | user-delegated | intent |
| D-9 | An older release that declares nothing | After the installs, the plugin list is read once more. Each lockfile plugin that is still missing, and that no settings file turns off, gets its own install command. The CONTRIBUTING snippet, the README's join section and `docs/team-rollout.md` say so. "Manual install" in `docs/onboarding.md` says so for the two toolkits and shows both commands. In onboard's own flow, item 4 of Step 8 gets one sentence: after the restart, run `/second-shift:doctor`, which names a plugin that is still missing. Changed in build: the review found that "Manual install" left both toolkits out on an older release. | user-delegated | intent |
| D-10 | The CONTRIBUTING snippet | It gets the rule of D-7 as one bullet in its item 2, with the plugin names. Its item 3 gets the second look of D-9, which runs under the same yes and keeps the exclusions of item 2. It stays the same text in every repo. | user-delegated | intent |
| D-11 | Where the README changes | The join section, the end of step 3, the "missing your accelerators" row, and the `dev-pipeline` row of the plugin table. | user-delegated | intent |
| D-12 | Which docs change | `docs/onboarding.md`: "Manual install" names `second-shift` and `dev-pipeline` as the commands, and says what the second brings in. `docs/team-rollout.md`: the install bullet. `docs/namespaces.md` rule 3: which arrows a manifest declares, and that no plugin declares `design-toolkit`. | user-delegated | intent |
| D-13 | Text that becomes false | It is corrected in seven files. `docs/onboarding.md`: "Any other plugin can be turned off the same way" becomes true for `design-toolkit` only, because `dev-pipeline` needs the two toolkits. `doctor.sh` and `doctor-selftest.sh`: the comments that no plugin declares a dependency, or that the lane runs with any plugin off. D-15 holds the message that also changes there. Both copies of `SECOND-SHIFT.md`: the "Any other subset" sentence says that `dev-pipeline` needs both toolkits. The opt-out texts in both copies of `SECOND-SHIFT.md`, in `docs/team-rollout.md` and in the README say to keep both toolkits on wherever `dev-pipeline` is on. Changed in build: the review found that the opt-out texts still offered the switch for any plugin, and with these fields that puts an error on `dev-pipeline`. | user-delegated | intent |
| D-14 | The consent note | The template `SECOND-SHIFT.md` and this repo's copy `.claude/SECOND-SHIFT.md` say in the intro that installing `dev-pipeline` also installs `review-toolkit` and `intake-toolkit`. | user-delegated | intent |
| D-15 | `doctor` and the session-start check | One line of `doctor` changes: the opt-out line for `review-toolkit` and `intake-toolkit`. It no longer calls the opt-out sanctioned. It says that `dev-pipeline` needs the toolkit turned on, and for `review-toolkit` it also names `intake-toolkit`. It gives the way out: delete the `false` entry, or turn the plugins that need it off too. It stays a warning with exit code 0, and `doctor` does not check whether `dev-pipeline` is on. The rest of the output does not change, and neither does the session-start check. Each names every missing lockfile plugin, and its install command stays correct for each. The template `second-shift-doctor.sh` and its copy stay as they are. Departs from the ticket's Scope: the ticket asked for the shorter install in all consumer templates, and this row leaves the session-start script out. Changed in build: the review found that `doctor` called an opt-out sanctioned that now puts an error on `dev-pipeline`, and https://github.com/manoldonev/second-shift/issues/1682#issuecomment-8044686560 settles the new line. | user-delegated | intent |
| D-16 | Why both still report a missing plugin | Both walk the plugins of the lockfile and read no manifest. run: `grep -n "jq -r '.plugins \| keys" plugins/second-shift/skills/doctor/tools/doctor.sh` → two loops over the lockfile. run: `grep -n "to_entries" plugins/second-shift/templates/consumer/second-shift-doctor.sh` → the loop reads `.plugins` of the lockfile | codebase-derived | fact |
| D-17 | The lockfile | It lists every plugin, as today. Onboard's call of `pin-resolve.sh` keeps all its names. | user-delegated | intent |
| D-18 | The test | New cases in `scripts/committed-config-selftest.sh`, which already compares the marketplace, `plugins/` and the lockfile. They walk the declared names from each plugin of the real manifests. No new suite. CI runs no `claude plugin install`. | user-delegated | intent |
| D-19 | Criterion without a test | AC-3 is exempt. It is instruction text of the onboard skill, the README and the docs. The operator allowed this for pure docs or instruction text ("Delegate wording-only skips"). | user-delegated | intent |
| D-20 | The real install | `PM-1` and `PM-2`, after the merge. AC-1 and AC-2 stay criteria. At review they are judged by the manifests and D-18. No plugin is installed on the operator's machine for this ticket, also not in a separate config directory, because runs are active there. | user-delegated | intent |
| D-21 | PR title | `feat(dev-pipeline,intake-toolkit,second-shift): installing dev-pipeline also installs the plugins it needs`. The `Changelog:` trailers name the two declarations and say that `dev-pipeline` needs both toolkits turned on. The migration is for a person or repo that turned one off: turn it on again, or turn `dev-pipeline` off too. Departs from the ticket's Goal: A consumer runs fewer install commands, and nobody has to migrate. Changed in build: the review found that `Migration: none` is false for an install with `dev-pipeline` on and a toolkit off. | user-delegated | intent |

Options weighed:

- D-2: (a) bare names in `plugin.json` — works in each copy of the marketplace; (b) the field in `marketplace.json` — a second place that describes a plugin; (c) names with a version range — releases create no tags for it, and a wrong range turns `dev-pipeline` off. The agent (user-delegated) chose (a) because the ticket names `plugin.json` and excludes ranges.
- D-7: (a) leave out only what a printed line brings in — correct on a half-installed machine; (b) never print the two toolkits — a machine with `dev-pipeline` and no `intake-toolkit` gets no fix. The agent (user-delegated) chose (a) because the ticket words it that way.
- D-8: (a) say it — the reader sees why a plugin has no command; (b) leave it out silently — looks as if it was forgotten. The agent (user-delegated) chose (a) because the skill has this rule for a plugin at user scope.
- D-9: (a) look once more after the installs, "Manual install" included — works at every release; (b) compare release numbers first — a number to keep in several texts; (c) No new mechanism: rely on the session-start check — the teammate learns it one restart later. The agent (user-delegated) chose (a) because a repo can be pinned to an older release.
- D-10: (a) name the plugins in the snippet — the session shows the short list before the yes; (b) only the second look — the list before the yes still has all commands. The agent (user-delegated) chose (a) because AC-3 asks for the short list, and D-9 covers a stale copy.
- D-11: (a) these four places — each names the install or the plugin; (b) the join section only — the other places would show more commands. The agent (user-delegated) chose (a) because AC-3 asks for the same commands.
- D-12: (a) these three files — each describes the install or the links; (b) the install texts only — rule 3 would not say which link Claude Code enforces. The agent (user-delegated) chose (a) because rule 3 is where a maintainer looks.
- D-13: (a) correct the sentences, the opt-out texts included — small, and no text contradicts the manifests; (b) leave them — they tell a reader to turn off a plugin that `dev-pipeline` needs; (c) also check for that setup in `doctor` — the operator ruled that case out as theoretical. The agent (user-delegated) chose (a) because it adds no handling of that case.
- D-14: (a) one sentence in both copies — a teammate reads it before the trust prompt; (b) no change — the note would not say that one install brings three plugins. The agent (user-delegated) chose (a) because the note exists for consent.
- D-15: (a) no change — each printed install command still works, but `doctor` calls an opt-out sanctioned that breaks `dev-pipeline`; (b) a shorter install fix line — a changed message and a file under `.claude/tools/` that a lane build cannot edit; (c) change only the opt-out line of the two toolkits — true for every reader, with no new check; (d) also check whether `dev-pipeline` is on — handles a case that the ticket leaves out. The agent (user-delegated) chose (c) because the decision on the ticket asks for it.
- D-17: (a) every plugin — `doctor` finds a missing one; (b) only the plugins that a person installs by hand — a missing toolkit goes unseen. The agent (user-delegated) chose (a) because AC-5 asks for it.
- D-18: (a) extend the present suite — no new file and almost no run time; (b) a real install in CI — needs Claude Code on the runner. The agent (user-delegated) chose (a) because a wrong name in the field turns `dev-pipeline` off for everyone.
- D-19: (a) exempt — no test can prove wording; (b) search the texts for words — the repo forbids it. The agent (user-delegated) chose (a) because of that rule.
- D-20: (a) post-merge checks — they use the real release; (b) a recorded install before the merge — touches the plugin state of a machine with active runs. The agent (user-delegated) chose (a) because the operator asked for no install now.
- D-21: (a) `feat` with a migration line for an install that has a toolkit turned off — the release notes name the case; (b) `feat` with `Migration: none` — false for that install; (c) `fix` — hides it in a patch; (d) a breaking change — a major release for a case that the operator ruled out. The agent (user-delegated) chose (a) because the note is true for everyone and the operator called the case theoretical.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-5

AC-1: from the shipped manifests, a walk over the declared names that starts at `dev-pipeline` reaches exactly `review-toolkit` and `intake-toolkit`, and one that starts at `intake-toolkit` reaches exactly `review-toolkit`. Every declared name is a plugin that `marketplace.json` lists
AC-2: the same walk reaches no plugin when it starts at `review-toolkit`, at `second-shift` or at `design-toolkit`
AC-3: exempt — only instruction text of the onboard skill, the README and the docs (D-19)
AC-5: every plugin that a plugin of this repo's lockfile declares is itself in the lockfile, so `doctor` and the session-start check, which walk the lockfile, name it when it is missing. The case fails when nothing is declared

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The install commands at the end of onboarding | decided (D-7) |
| S-2 | The line for a plugin that another one brings in | decided (D-8) |
| S-3 | The CONTRIBUTING snippet | decided (D-10) |
| S-4 | The README's install texts | decided (D-11) |
| S-5 | The consent note | decided (D-14) |
| S-6 | A machine with all plugins, after the update | decided (D-5) |
| S-7 | An install from an older release | decided (D-9) |
| S-8 | The output of `doctor` and the session-start check | decided (D-15) |
| S-9 | `dev-pipeline` on, a needed toolkit turned off | out-of-scope — the operator ruled it out as theoretical |
| S-10 | `/second-shift:local-dev-refresh` | out-of-scope — it updates each installed plugin by name, and one update does not update the others |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body as written. spec-reviewer ran once: no blocker, 5 gaps. They changed D-8, D-9, D-12, D-13, D-15 and the ticket. The probe ran once on the finished record: no blocking guess-point. Its 3 guess-points changed D-9, D-10 and D-13.

Split: not triggered. Two manifests, one suite and the install texts fit one build session.

Explore: done. Read the onboard skill, `doctor.sh`, the session-start check, the consumer templates, the README and docs, the release scripts, the evals that load a plugin by folder, and the records of #1664, #1670, #1671 and #1679. Read Claude Code's plugin docs and the log of the #1615 test. No plugin was installed.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12

Post-merge scan: PM-1 and PM-2 hold the real install and the auto-update.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
