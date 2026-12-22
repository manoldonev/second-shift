# Decision record — #1212 Onboard's CONTRIBUTING snippet carries a paste-ready first message for a joining teammate

Receipt: v6

## Summary

The CONTRIBUTING snippet that onboard prints gains one message that a new teammate pastes into Claude Code. The session then reads the consent doc, shows the install commands, waits for a yes, runs them and says what is left. The README and the rollout doc point at the message. The change is skill text and docs only. The exact snippet is in the ticket body.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | The exact wording | The snippet in the ticket body, copied as it is. It keeps the heading `## second-shift toolkit`. The build may fix a wrong fact in it, and records that as a change to this row. | user-delegated | intent |
| D-2 | What onboard prints today | Prose, and no message to paste. run: `grep -c 'paste this message\|first message' plugins/second-shift/skills/onboard/SKILL.md` → 0 | codebase-derived | fact |
| D-3 | Does the session run the install commands | Yes, after it shows them and the teammate says yes. It reads `.claude/SECOND-SHIFT.md` first and installs nothing before the yes. | user-delegated | intent |
| D-4 | The marketplace is not registered | The message adds it with `claude plugin marketplace add <repo>@<ref>`, both from the lockfile. It leaves out the ref only when the lockfile has none. Departs from the ticket's Proposal as first filed (the body is amended): it told the message never to add the marketplace by hand. | user-delegated | intent |
| D-5 | The trap of a registration without a ref | It overrides a pinned repo's ref on that machine. run: `grep -n 'overrides the project pin' docs/team-rollout.md` → 68: "a user-level registration without a `ref` overrides the project pin" | codebase-derived | fact |
| D-6 | The marketplace is registered at another ref | The message changes nothing about the registration, because the teammate's other repos use it. The missing plugins stay in the list. The message says that they come from that ref. The same holds for a registration with no ref when the lockfile has one. | user-delegated | intent |
| D-7 | A pinned repo | It gets the same message. The ref comes from the lockfile. An installed plugin at another version is reported and not changed, because doctor prints the right command for each case. `latest` in the lockfile means that any installed version is fine. | user-delegated | intent |
| D-8 | A repo without `.claude/tools/second-shift-doctor.sh` | The message does not use that script. It reads the lockfile and asks the `claude` CLI. Departs from the ticket's Proposal as first filed (the body is amended): it left the install commands to the presence check. | user-delegated | intent |
| D-9 | The install command | `claude plugin install <plugin>@second-shift`, never with `--scope project`. A plugin counts as installed only under that full id. The CLI installs at user scope by default. run: `claude plugin install --help \| grep -c 'default: "user"'` → 1 | codebase-derived | fact |
| D-10 | A plugin that is turned off | The message skips a plugin that the repo, local or user settings turn off, as the presence check does. | user-delegated | intent |
| D-11 | The README and `docs/team-rollout.md` | Each points at the message in the repo's CONTRIBUTING file and keeps its steps by hand. Neither repeats the message. A repo that onboarded earlier has no message, so the steps by hand stay. | user-delegated | intent |
| D-12 | Re-onboarding | Step 8 prints the snippet on every run. When `CONTRIBUTING.md` at the root, in `.github/` or in `docs/` already has the `## second-shift toolkit` section, onboard says to replace that section. It does not write the file. | user-delegated | intent |
| D-13 | The message works when it is pasted as a whole | It is one fenced block inside the snippet. It starts with plain words, because a first `/` or `!` starts a command or shell mode. The skill prints the snippet inside a longer fence, so that the inner fence survives. | user-delegated | intent |
| D-14 | The check that the message works for a teammate | It is the post-merge check PM-1. No diff can show it. | user-delegated | intent |
| D-15 | Tests for AC-1 to AC-6 | All six are exempt. Each one is instruction text or docs, and only a banned grep for prose could test it. The operator delegated these skips for this batch: "Delegate wording-only skips". | user-delegated | intent |
| D-16 | The overlap with #1189 | #1189 also edits `docs/team-rollout.md`, in "Upgrades" only. This ticket edits "Every engineer — first contact" only. The two builds do not run at the same time, or the second one rebases. | user-delegated | intent |

Options weighed:

- D-1: (a) Fix the text at intake — the build copies it, and the review compares it; (b) Leave the wording to the build — each review round can reopen it. The agent chose (a) because the text is cheap to change later.
- D-3: (a) Show, wait for a yes, then run — one more answer from the teammate, and the decision stays theirs; (b) Only show the commands — the teammate copies up to seven lines; (c) Run at once — code installs before the teammate agrees. The agent chose (a) because it keeps the decision and saves the copying.
- D-4: (a) Add it at the lockfile's ref — the installs work, and the ref is the repo's; (b) Never add it — each install fails, and doctor is not there to help; (c) Send the teammate back to the trust dialog — a folder that is already trusted may not show it. The agent chose (a) because the trap is a missing ref, and this command has the ref.
- D-6: (a) Report it and still offer the installs — nothing changes for other repos, and a pinned repo can get another version until doctor's fix; (b) Re-point it — the plugins of every other repo on the machine follow the new ref; (c) Hold the installs — the teammate has no doctor to explain the fix. The agent chose (a) because one machine has one registration, and doctor must be installed to help.
- D-7: (a) One message, versions left to doctor — no second set of repair commands; (b) A second message for a pinned repo — two texts to keep correct. The agent chose (a) because doctor already prints the command for each case.
- D-8: (a) Read the lockfile and ask the CLI — works in every onboarded repo; (b) No new mechanism: run the presence check — it exists in most repos, but it is silent without `jq` and does not see a missing marketplace. The agent chose (a) because it covers a repo without the script.
- D-10: (a) Skip it — the opt-out holds; (b) Install every plugin of the lockfile — it undoes a personal choice. The agent chose (a) because the opt-out is a documented right.
- D-11: (a) Point at the message — one copy to keep correct; (b) Repeat it in both docs — three copies that drift. The agent chose (a) because one copy is enough.
- D-12: (a) One sentence in the hand-off — it costs one line; (b) Say nothing — the repo keeps the older section, or gets two; (c) Onboard edits CONTRIBUTING — a new write to a file that the team owns. The agent chose (a) because onboard prints the snippet by design.
- D-13: (a) One fenced block — GitHub shows a copy button for it; (b) Plain numbered steps — the teammate selects them by hand and loses the inline code marks. The agent chose (a) because a whole copy is one click.
- D-14: (a) A post-merge check — the review does not score it; (b) A criterion — every review round fails it. The agent chose (a) because it needs a real new machine.
- D-15: (a) Exempt all six — the review reads the diff; (b) A grep for the message — the repo forbids it. The agent chose (a) because the operator delegated it for wording.
- D-16: (a) Note it, and build one after the other — no conflict; (b) Leave the rollout doc to #1189 — that ticket does not cover this section. The agent chose (a) because the sections are different.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6

AC-1: exempt — skill text; the review compares it with the ticket's snippet (D-15)
AC-2: exempt — skill text; the review reads the diff (D-15)
AC-3: exempt — skill text; the review reads the diff (D-15)
AC-4: exempt — skill text; the review reads the diff (D-15)
AC-5: exempt — docs; the review reads the diff (D-15)
AC-6: exempt — skill text; the review reads the diff (D-15)

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The CONTRIBUTING snippet that onboard prints | decided (D-1) |
| S-2 | What the pasted message does before a yes | decided (D-3) |
| S-3 | The message on a machine without the marketplace | decided (D-4) |
| S-4 | The message on a machine at another ref | decided (D-6) |
| S-5 | The message in a pinned repo | decided (D-7) |
| S-6 | Onboard's hand-off on a re-onboard | decided (D-12) |
| S-7 | README, "Joining a repo that already uses it" | decided (D-11) |
| S-8 | `docs/team-rollout.md`, "Every engineer — first contact" | decided (D-11) |
| S-9 | The session-start check and `/second-shift:doctor` | out-of-scope — the ticket excludes any change to them. |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: the ticket body, amended for the change to user-scope installs, with a criteria block added. spec-reviewer: no blockers. Its two warnings and four notes are resolved in D-6, D-7, D-9, D-12 and the ticket. The probe found no guess-point, and all six criteria are covered.

Split: not split. One skill step and two doc sections fit one build session.

Explore: done. Read onboard's Steps 2 and 6 to 8, doctor, the presence check, the two docs and the Claude Code plugin docs. Ran the message twice in a scratch repo with a fake plugin CLI: a pinned repo with no marketplace, and a repo on `stable` with the marketplace at another ref. Both runs showed the right commands and installed nothing.

Fan-out: failed — Workflow tool unavailable in this session

Dup-scan: no candidates at or above threshold 12.

Post-merge scan: one post-merge check written, PM-1. No criterion needs the merge.

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Fan-out: failed — Workflow tool unavailable in this session

</details>
