# Decision record — #1884 Unattended sessions start without the operator's account connectors

Receipt: v8

## Summary

Under GitHub the build and the lead review of a run start without the connectors of the operator's claude.ai account. Under Jira a run keeps the connector that its tracker or design tool is read through, and turns the others off by name. A GitHub run with Figma frames stays as it is today.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How a GitHub session starts without the connectors | `spawn()` in `run.sh` puts `disableClaudeAiConnectors: true` into `--settings` when `mcp_families` gives nothing. That is a GitHub run with no frames from Figma. The review of another person's PR gets it too. The blind sessions have no MCP server under GitHub today, and that stays. From: F-2, F-7, F-10, F-14, F-25, F-28 | user-delegated | intent |
| D-2 | What a Jira run turns off | The launch check already reads the list of servers. `mcp_settings()` adds to `deniedMcpServers` the name of each server of that list for which all three are true. Its `source` is `claudeai`. Its `status` is `connected`. It offers no listed read of the session's families. A connector in another state stays, because the event shows none of its tools, so it can be the needed one. run: `jq` on the init event of a live session → 2 connectors with `needs-auth`, 0 tools of them. Each other server stays, and so do the names that the operator disabled for the repo. A name that the deny list would reject is left out, as today. The launch check itself gets no such list. From: F-3, F-16, F-24, F-27, F-30 | user-delegated | intent |
| D-3 | How a run knows that it needs a connector | A connector is needed when it offers one of the reads that the hook allows for the session's families, by its bare name. The hook prints its own list, so no second copy of the names exists. The comparison of a tool's server part with a server's name uses only the ASCII letters and digits. An unrelated connector with a tool of the same bare name also stays. This is an accepted limit. From: F-9, F-22 | user-delegated | intent |
| D-4 | A GitHub run with frames from Figma | It stays as today: the build and the lead review keep every connector. Figma can come from a connector, a plugin or a server, and no check tells which. A wrong guess ends a paid build. This is an accepted limit. From: F-8, F-9, F-25 | user-delegated | intent |
| D-5 | A connector tool that an operator allowed on purpose | It no longer works in a run where its connector is off. No config key brings it back. The `Changelog:` trailer carries a `Migration:` line for this case: add the service as an MCP server of your own. The Prerequisite section of the Jira tracker README says which connectors a run turns off. From: F-19, F-20, F-26 | user-delegated | intent |
| D-6 | What the two settings do | The key removes every connector and no other server, also for subagents and for connectors that load late. An `env` value of a settings file cannot undo it. A denied name removes that one connector and its server instructions. Lists of denied servers from several settings files add up. run: `claude -p --setting-sources user,project,local --mcp-config <2 local servers> --settings <jira part with the denied names of D-2>` → the 2 local servers, the connector with `getJiraIssue` and 2 connectors that wait for a sign-in and offer no tool, with the build's and with the blind sessions' setting sources. run: the same with `disableClaudeAiConnectors: true` → the 2 local servers alone, in the session and in a subagent. From: F-2, F-5, F-28 | codebase-derived | fact |
| D-7 | The commands that carry the launch check's list | Inputs: `mcp-settings <checkout> <families> [<base> [<init event file>]]`, where an empty base means none. The jira form of `args` takes the same file as an optional last argument. `lane-permission-hook.sh --list <families>` takes a comma list of jira and figma. Outputs: as today, with the names of D-2 in `deniedMcpServers`. `--list` prints the bare names of the listed reads. Errors: as today. A file that is missing or is no init event adds no name and stops nothing. | user-delegated | intent |
| D-8 | A later Claude Code version that ignores a setting | The tests prove that each session gets the settings. No check of a run reads the effect, and no run stops over it. The `source` field of the init event is measured on Claude Code 2.1.358. When it is missing, no connector is turned off. This is an accepted limit. From: F-18, F-29 | user-delegated | intent |

Options weighed:

- D-1: (a) the settings key — documented, and no other settings file undoes it; (b) `ENABLE_CLAUDEAI_MCP_SERVERS=false` in the environment — the same effect, and it also reaches a `claude` that a session starts, but an `env` block of a settings file undoes it; (c) `--strict-mcp-config` — it also drops the servers of the repo, the plugins and the operator. The agent (user-delegated) chose (a) because it holds against the settings files that the problem is about.
- D-2: (a) deny the unneeded connectors by name from the launch check — no new session, and the needed one stays; (b) leave Jira as it is — no change, but a repo that reads Jira through a connector keeps every other connector too; (c) hide their tools with `--disallowedTools` — one flag for all sessions, but the connectors still connect and their instructions stay in the session; (d) `allowedMcpServers` — it also blocks each other server that the list does not name. The agent (user-delegated) chose (a) because the ticket asks that only the needed connector stays.
- D-3: (a) the hook's list of reads — it keeps each connector whose reads a run allows today, pages linked from the ticket included; (b) only `getJiraIssue` and `get_design_context` — fewer names, but a second list, and a connector that offers only the linked pages goes; (c) the connector's display name — no list, but a server can have any name. The agent (user-delegated) chose (a) because nothing that the hook allows today is lost.
- D-4: (a) as today — nothing breaks, and the connectors stay in these runs; (b) a launch check as under Jira — the unneeded ones go, for one more session before the claim; (c) turn all off — a repo that reads Figma through a connector ends a paid build. The agent (user-delegated) chose (a) because it is the smallest thing that keeps Figma working.
- D-5: (a) a migration line — no new key; (b) a config key that keeps a connector — the tool works on, but no case of such use was observed. The agent (user-delegated) chose (a) because no present user needs the key.
- D-7: (a) an optional last argument with the file — each present call keeps its form; (b) the file at a fixed place beside the MCP config — no argument, but a hidden link between two files. The agent (user-delegated) chose (a) because the call shows what it uses.
- D-8: (a) tests of the settings alone — no cost in a run; (b) read the init event of each session — a new output format for the build and the review; (c) stop a run that still has connectors — a new stop, which only the operator decides. The agent (user-delegated) chose (a) because no such change of Claude Code was observed.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: in a github run with no frames, and in one with frames under `claude-design`, the `--settings` of the build and the lead review have `disableClaudeAiConnectors` true. The review of another person's PR has it too. The blind sessions still get `--strict-mcp-config`. The present case `(own)` that expects only `env` in the settings of a `--review-only` session changes with it
AC-2: in a jira run, the launch check's event has two connected connectors with no listed read. `deniedMcpServers` names both in the build, the lead review, pass 1, the plain review and the outsider session, beside a server that the operator disabled. One name has a space and brackets. With Figma frames, the blind sessions also deny a connector that offers only Figma reads
AC-3: in the same run, no session denies the connector with `getJiraIssue`, a connector that is pending, failed or waiting for a sign-in, or a connected server that is no connector and offers no listed read. With Figma frames, the build and the lead review keep the connector with the Figma reads. No session has `disableClaudeAiConnectors`. The settings of the launch check have neither the key nor a name from its event
AC-4: in a github run with frames from Figma, with the provider set to figma and with none set, the settings of the build and the lead review have neither the key nor `deniedMcpServers`

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | `plain-review.sh` and hook commands that `run.sh` calls | contract (D-7) |
| S-2 | The servers of the build and the lead review | decided (D-1, D-2, D-4) |
| S-3 | The servers of the blind sessions of a run | decided (D-1, D-2) |
| S-4 | The release note and the Jira tracker README | decided (D-5) |
| S-5 | A blind review of a Jira ticket started by hand | out-of-scope — it has no launch check, so it stays as today |

## Checks

- `bash plugins/dev-pipeline/skills/run/run-review-only-selftest.sh`
- `bash plugins/dev-pipeline/tools/plain-review-selftest.sh`
- `bash plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh`

## Intake steps

Requirements: unattended. The ticket had no criteria, so this intake wrote AC-1 to AC-4 into it. spec-reviewer: 2 blockers, on the missing criteria and on a run that needs one connector. Both are settled, in the criteria, D-2 and D-4. Plan questions: 1 point. Changed: 1 (D-2, with AC-2 and AC-3). implementability-probe: complete, 4 criteria covered, 4 small guess-points, the 3 on the code settled in D-2, D-3 and the AC-1 line.

Split: not triggered. One change to the start settings of the sessions, in one plugin.

Explore: done. Read `spawn()`, `mcp_init()`, `jira_ready()`, `mcp_settings()`, `args()`, the permission hook and the cases on MCP access. Ran small live sessions with local servers.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: cli-switch-semantics opus 6 · need-matrix opus 6 · launch-site-census opus 6 · grant-path opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 0 · questions added 0

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | cli-switch-semantics | The variable removes every connector, and a settings `env` value wins over it | not material | not material — D-1 uses the settings key |
| F-2 | cli-switch-semantics | `disableClaudeAiConnectors` is documented and one-way (code.claude.com/docs/en/settings-reference) | new | became D-1, D-6 |
| F-3 | cli-switch-semantics | `deniedMcpServers` drops one connector by its exact display name | new | became D-2 |
| F-4 | cli-switch-semantics | `--disallowedTools` hides a connector's tools, and the connector still connects | new | not a row — option (c) of D-2 |
| F-5 | cli-switch-semantics | Subagents follow their session, and a `claude` started from Bash does not follow the key | new | became D-6 |
| F-6 | cli-switch-semantics | Without the wait, the init event can list no connector although they load later | not material | not material — the launch check waits for the servers |
| F-7 | need-matrix | `mcp_families` gives the need of a session at its start (`run.sh:1288`) | new | became D-1 |
| F-8 | need-matrix | The review prompt asks for frames of the ticket, the families read the record (`run.sh:1173`) | new | became D-4 |
| F-9 | need-matrix | Nothing tells where Figma comes from, and Jira has a launch check (`run.sh:2270`) | new | became D-3, D-4 |
| F-10 | need-matrix | The blind sessions have no connector under GitHub today | new | became D-1 |
| F-11 | need-matrix | The off switch takes the ticket read from a Jira run that reads through a connector | new | not a row — AC-3 keeps that connector |
| F-12 | need-matrix | The build's plan critic can need the frames (`run.sh:1105`) | not material | not material — D-4 leaves runs with frames as they are |
| F-13 | launch-site-census | `run.sh` starts sessions at three places, and none sets the switch | new | not a row — D-1 and D-2 cover the three |
| F-14 | launch-site-census | Under Jira the blind sessions load connectors too (`plain-review.sh:456`) | new | became D-1 |
| F-15 | launch-site-census | An init event shows connectors only when the session waits | not material | not material — the same as F-6 |
| F-16 | launch-site-census | The launch check and the sessions start from different places (`run.sh:2254`) | new | became D-2 |
| F-17 | launch-site-census | A hand-started blind review takes its flags from `args` (`plain-review.sh:535`) | new | not a row — surface S-5 |
| F-18 | launch-site-census | The fakes see the settings of a session, not its real servers | new | became D-8 |
| F-19 | grant-path | An allow rule of a loaded settings file lets a connector call through | new | became D-5 |
| F-20 | grant-path | The main checkout's `settings.local.json` also applies in a worktree | new | became D-5 |
| F-21 | grant-path | A wildcard inside a tool name grants nothing | not material | not material — a connector that is off needs no rule |
| F-22 | grant-path | The hook allows a listed read on any server, related or not | new | became D-3 |
| F-23 | grant-path | The blind sessions under GitHub start with no connector | not material | not material — the same as F-10 |
| F-24 | grant-path | `deniedMcpServers` keeps each server that it does not name | new | became D-2 |
| F-25 | premortem | An unset design provider also means Figma (`run.sh:1258`) | new | became D-1, D-4 |
| F-26 | premortem | A release note told users to allow another MCP tool by a rule | new | became D-5 |
| F-27 | premortem | A Jira run through a connector would keep every other connector | new | became D-2 |
| F-28 | premortem | An `env` block of a settings file undoes the variable, not the key | new | became D-1, D-6 |
| F-29 | premortem | A later Claude Code version can change the switch, and the tests stay green | new | became D-8 |
| F-30 | premortem | One missed start place makes the launch check and the sessions disagree | new | became D-2 |

### Snapshot

    The brief of this intake named the fan-out pool, so the session read both before its own exploration. This snapshot therefore holds only what the ticket states.

    Register:

    - How a session starts without the account connectors: an environment variable, perhaps documented.
    - Whether one connector can stay while the others go: open.
    - How a run knows that it needs a connector: the config names the tracker and the design provider.
    - Whether subagents follow the setting: open.

</details>
