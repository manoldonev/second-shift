# Decision record — #1769 The lane no longer starts servers or carries a saved login

Receipt: v8

## Summary

`run.sh` no longer starts servers, and the lane's review no longer gets a headless browser. `design.liveRender.servers` and `design.liveRender.storageState` stay legal in the config for one more major release, and nothing acts on them. `frame-compare` loses the part that only the lane used. The build starts from a main that already holds #1755 to #1757 and #1760 to #1768. Find each place by its text, not by a line number. When an earlier ticket removed a place already, skip it.

Open regions: none.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | What goes and what stays | The two items under the ticket's "What goes" go. `readyProbe`, `command`, `smokeCommand`, `frame-compare` for a person, and both design providers stay. | user-answered | intent |
| D-2 | What goes in `run.sh` | Each `servers_*` and `server_*` function, `port_listeners`, `leader_id`, `started_group_ours`, every `SERVER*` variable, `STORAGE_STATE`, `LANE_BROWSER`, `LANE_BROWSER_PKG` and `browser_armed`. So do their calls, the stop calls in `terminal`, the traps and the close-out, the end `env-lsof`, the browser's `--mcp-config` file, its grants and its prompt lines. | user-delegated | intent |
| D-3 | What must not go with it | `group_alive` and `group_stop` stay and move beside `bounded`, because the stop of each session uses them. The `--mcp-config` of a Jira run stays too. run: `grep -n 'group_stop "' plugins/dev-pipeline/skills/run/run.sh` → `reap` calls it for the session | codebase-derived | fact |
| D-4 | The review prompt on design frames | It is the text that a run without servers gets today: render every screen with the repo's render command, then "Compare each screen with its frame." The stops `render-unavailable` and `frames-unlocatable` stay. | user-delegated | intent |
| D-5 | Whether the cut of `run.sh` holds | Yes. run: `run-stop, run-design and run-rows selftests, x2 and x3 of run-claim, and replay-selftest on the trial` → 64, 45, 130, 4 and 111 passed, 0 failed. shellcheck is clean | codebase-derived | fact |
| D-6 | The line in a run | A run whose config sets one of the keys to a value other than null logs one line at the start of the preflight. It names each such key as ignored, and says to start the service yourself and to name it in `readyProbe`. Add these two keys to the line that #1767 logs for its ignored keys. The value of a key is never read. | user-delegated | intent |
| D-7 | The schema and the lint | Both keys stay in the schema with no `type` and no child keys, and a description that says ignored. So any value passes. The lint exits 0 and names each set key as ignored on its `OK` line, in the way that #1767 does it for `testRunners`. The `servers[]` rules in the lint's code go. The two copies of the schema stay equal. | user-delegated | intent |
| D-8 | How `doctor` shows it | It needs no change, because it shows the last line of a passing lint, which is the `OK` line of D-7. | user-delegated | intent |
| D-9 | What goes in `doctor` | The check of the servers' env files, the check of the storage-state file, and the servers part of the Java check. Their fixtures and cases go. `MAIN_ROOT` goes there when no other line reads it. | user-delegated | intent |
| D-10 | A backend that is down | With `readyProbe`, the run ends `env-not-ready` before it renders, and names the URL. This is today's behavior, after the build. Without `readyProbe`, the smoke goes red as today. No new check comes. | user-delegated | intent |
| D-11 | What goes in `frame-compare` | The section "Facts a caller gives" goes whole, with each sentence elsewhere that depends on it: a browser server, a started server or a head SHA from the caller, and the lane review as a caller. The description of the skill loses the headless browser. The rule for a session that cannot ask stays. | user-delegated | intent |
| D-12 | What moves or stays in `frame-compare` | The paragraph "A page that does not show the app" with its two labels moves to section 4, for each browser, because the login rule there needs it. "When a review loads this skill" stays, without its words on the lane review. The Playwright tools stay for `playwright-extension`. | user-delegated | intent |
| D-13 | Who still loads "When a review loads this skill" | Two reviews that a person starts. Neither gives a fact of the removed section. run: `git grep -n 'When a review loads this skill' -- plugins/dev-pipeline/skills/review plugins/review-toolkit/skills` → `review/SKILL.md` and `review-lead/SKILL.md`, with the PR, the ticket and the frame URLs only | codebase-derived | fact |
| D-14 | Onboarding | The question about servers and the question about a login file go. One sentence says that the operator starts each service that the render needs, and that `readyProbe` names it. A re-onboard proposes to remove the two keys. | user-delegated | intent |
| D-15 | Docs | `docs/live-render.md` loses "Servers the run starts", the headless browser and the storage-state key, and says who starts a service. `docs/privacy.md` loses the headless browser. `docs/config-schema.md` lists both keys as ignored. The harness's own login file and the heading "Your own Chrome for an interactive comparison" stay. Nothing else is shortened: #1771 does that. | user-delegated | intent |
| D-16 | Suites that go | `run-servers-selftest.sh`, `run-storage-state-selftest.sh` and `servers-cleanup-selftest.sh`, with their entries in the list of slow suites. The third one runs the first one. `base_port` goes from `run-selftest-lib.sh`. run: `grep -l 'base_port' plugins/dev-pipeline/skills/run/*.sh` → the lib and the servers suite only | codebase-derived | fact |
| D-17 | Tests of the new behavior | Case `x3` in `run-claim-selftest.sh` sets both keys beside a dead probe: one line names both keys, the server's start command never runs, and the stop names the probe. Case `z5` in `run-record-selftest.sh` sets both keys beside a live probe: the run is approved, the review gets no `--mcp-config`, no `Skill(` grant and no `frame-compare`, and its prompt has the sentence of D-4. | user-delegated | intent |
| D-18 | Tests of the lint and `doctor` | The lint's table gets one row for each key with an odd value: it passes and names the key. The rows of the `servers[]` rules go. No new `doctor` case comes. | user-delegated | intent |
| D-19 | The replay kit | No file in `review-replay-eval` changes. Its `lane-review.sh` keeps a `SERVERS=""` that nothing reads. The kit copies functions out of `run.sh` by name, and none of those names goes. run: `grep -c 'servers_\|browser_armed\|group_' plugins/review-toolkit/evals/review-replay-eval/replay.py` → 0 | codebase-derived | fact |
| D-20 | Migration note | One bullet in the v21.0.0 entry of `docs/migrations/README.md`: both keys are ignored in v21, and v22.0.0 refuses them. Delete them. Start the services yourself before a run, and set `readyProbe`. For exact values, a person runs `/design-toolkit:frame-compare`. Update all second-shift plugins together. | user-delegated | intent |
| D-21 | PR title and trailer | `refactor(dev-pipeline)!: a run no longer starts servers or loads a saved login`. Breaking, because a repo that set `servers` must now start them itself. The other touched plugins do not break, so the scope leaves them out. The `Changelog:` trailer has a `Migration:` line with D-20. | user-delegated | intent |
| D-22 | Size and stop | About 1,000 lines go, tests included. Outside tests and docs at most 25 come. When it needs more, the build stops and says so in the PR body. | user-delegated | intent |

Options weighed:

- D-1: (a) both items — the lane review compares pictures by eye, as in every known repo today; (b) keep the feature for a trial in one repo — its upkeep goes on with no user. The operator (user-answered) chose (a) because they approved the plan with two exceptions, and neither one is this. Operator: "all sounds good except intake -- duplicate scan and design -- doubled claude design and figma"
- D-2: (a) remove every part that only the servers or the browser use — no dead code is left; (b) leave the functions unarmed — dead code that still needs repairs. The agent (user-delegated) chose (a) because the ticket says that removal means removal.
- D-4: (a) the present text for a run without servers — nothing changes for a repo that sets neither key; (b) new text on how to compare values — a replacement that the ticket does not name. The agent (user-delegated) chose (a) because the ticket asks for the same behavior as before.
- D-6: (a) one log line at the start — the operator sees it before any session is paid; (b) a refusal — the ticket wants the key accepted; (c) also a line on the pull request — more text for a config matter. The agent (user-delegated) chose (a) because the ticket asks for one line.
- D-7: (a) keep the keys without a shape — an ignored value cannot fail; (b) keep the shape rules — a value that nobody reads could still fail the lint. The agent (user-delegated) chose (a) because the ticket says accept and ignore.
- D-8: (a) no change — the `OK` line already reaches `doctor`; (b) a WARN for each key — more code for the same words. The agent (user-delegated) chose (a) because the message of #1767 takes the same way.
- D-9: (a) remove the three parts — no warning about files that nothing reads; (b) keep them until the keys are refused — a warning that tells people to create a useless file. The agent (user-delegated) chose (a) because the ticket names their parts of `doctor`.
- D-10: (a) no new check — a down backend is found after the build, as today; (b) probe before the claim — it saves a build, and it is new behavior that the ticket does not name. The agent (user-delegated) chose (a) because the ticket allows no replacement.
- D-11: (a) the whole section goes — about 60 lines, and only the lane gave these facts; (b) keep it for other callers — no caller in the repo gives them. The agent (user-delegated) chose (a) because the ticket removes the lane half.
- D-12: (a) move one paragraph and keep the review section — a login page is still never compared with a frame; (b) remove both — two reviews and the operator's own Chrome lose a rule. The agent (user-delegated) chose (a) because the ticket keeps the skill for a person.
- D-14: (a) one sentence — a new repo learns who starts the service; (b) nothing — the first run stops on a backend that nobody named. The agent (user-delegated) chose (a) because it replaces 18 lines with one sentence.
- D-15: (a) remove what is false — #1771 shortens the docs later; (b) rewrite the page now — work that is done twice. The agent (user-delegated) chose (a) because it is the smaller change.
- D-17: (a) extend two present cases — no new suite and no new server; (b) a new suite for ignored keys — slower and larger. The agent (user-delegated) chose (a) because both cases already have a probe and frames.
- D-18: (a) one row for each key — the message of the lint has a test; (b) also a `doctor` case — it would test the lint a second time. The agent (user-delegated) chose (a) because `doctor` does not change.
- D-20: (a) one bullet that names the next refusal — a consumer can delete the keys in time; (b) the trailer alone — easy to miss in a major release. The agent (user-delegated) chose (a) because the consumer must act.
- D-21: (a) `refactor` with `!` — a major for dev-pipeline, a patch for the others; (b) `feat` with `!` — it claims a new capability for the others; (c) not breaking — a repo that used `servers` finds its backend down without a warning in the version. The agent (user-delegated) chose (a) because nothing new can be done, and an earlier removal had the same form.
- D-22: (a) a stop rule — the change stays a removal; (b) no rule — review rounds can add machinery. The agent (user-delegated) chose (a) because the epic is about fewer lines.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: none — the ticket has a "Done when" list and no AC block. D-17 and D-18 name the behavior that the tests must show.

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The run log of a repo that sets a key | decided (D-6) |
| S-2 | The lint's output on an ignored key | decided (D-7) |
| S-3 | The `doctor` output on an ignored key | decided (D-8) |
| S-4 | The stop when the backend is down | decided (D-10) |
| S-5 | The lane review's prompt and tools | decided (D-4) |
| S-6 | `frame-compare` started by a person | decided (D-12) |
| S-7 | The onboarding question on the render | decided (D-14) |
| S-8 | A leftover server of a run killed before the update | out-of-scope — no known repo sets `servers`, so no such process exists |

## Checks

- test -z "$(git grep -lE 'lane-browser|LANE_BROWSER|browser_armed|env-lsof|servers_(start|stop|wanted|check)|server_held|Facts a caller gives|base_port|run-servers-selftest|run-storage-state-selftest|servers-cleanup-selftest' -- . ':!CHANGELOG.md' ':!docs/plans' ':!docs/migrations')"
- bash scripts/check-dispatchers-and-readers.sh
- cmp schema/second-shift.config.schema.json plugins/dev-pipeline/tools/second-shift.config.schema.json

## Intake steps

Requirements: the ticket body as written. spec-reviewer: needs revision, with no blocker and 8 findings. D-3, D-6 to D-12 and D-15 to D-17 settle them. No implementability-probe, because the ticket has no AC block.

Split: not split. One removal with one approval, and it fits one build session.

Explore: done. Searched for each reader of the two keys on main at `2bb588a8`. Made the cut of `run.sh` and the change to case `x3` on a trial copy, and ran suites there.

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
