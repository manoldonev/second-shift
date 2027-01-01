# Decision record — #1876 An unattended review of another person's PR takes its config, git hooks and files from the base branch

Receipt: v8

## Summary

`run.sh --review-only` on another person's PR takes its config from the repo's base branch or from an untracked file of the operator. Its git calls start no hook. Each blind session, on every PR, opens only its own copy and its own scratch folder. The decision record stays out of the blind sessions on a repo whose default branch has no config. Printed commands quote each branch name.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or a test, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where the config of a `--review-only` run on another person's PR comes from | The rule that `own_config` in `plain-review.sh` has: an untracked `SECOND_SHIFT_CONFIG`, then the config of the base commit, then an untracked config of the main checkout. `own_config` changes in two points: a `SECOND_SHIFT_CONFIG` that names no file is skipped, and a config that is not JSON is told apart from a missing one. A new small command of `plain-review.sh` prints the config and where it came from. The run keeps it as `CONFIG_JSON`. Each tool and each session of the run gets the same text, never the file on disk. When no config counts, that text is `{}`. The checks get no `SECOND_SHIFT_CONFIG`, as today. The run does not look at `second-shift.config.local.json`, whose value a review does not use. When a tracked config on disk has an edit that is not committed, one log line says that it does not count. From: F-1, F-13 | user-delegated | intent |
| D-2 | When the run settles whose PR it is at the launch | Before the first value is taken from the config. `gh pr view` of the PR gives `headRefOid` too, and `pr-own.sh` is asked at that commit. Then, for another person's PR, the hooks go off (D-5), `origin` is fetched, `own-base`, called with `origin/<baseRefName>` of the PR, names the base, and the config is read. Only then come the tracker, the labels, the key pattern, the plans folder and the base branch. No value comes from two configs. From: F-2, F-23 | user-delegated | intent |
| D-3 | What a PR that changes the check commands gets | The commands of the base, at the PR's head. When the config is the base's and the PR changes `commands` between its merge base and its head, the run block on the PR says so and names the base commit. When such a run ends red in its checks, the detail says where the commands came from. A PR that removes a script which the base's command names is red. That is accepted. The checks that the decision record lists run as today. From: F-13, F-14, F-19 | user-delegated | intent |
| D-4 | What a repo with no config on its default branch gets | The untracked config of the operator. Without one, what a run from a checkout of the default branch does today: no fallback is added. When the run then refuses the PR for its base, `env-pr-not-reviewable` also prints `git -C <main checkout> remote set-head origin <base>`, each argument quoted. From: F-14, F-15, F-20 | user-delegated | intent |
| D-5 | How hooks go off for another person's PR | In one place. The run adds `core.hooksPath=/dev/null` and `core.fsmonitor=false` to its own environment through `GIT_CONFIG_COUNT`, `GIT_CONFIG_KEY_<n>` and `GIT_CONFIG_VALUE_<n>`, after entries that are there already. So they reach each git call of the run, its tools and its sessions. Hooks of the operator are off there too. Each command that runs the PR's code gets the environment without these entries: the setup, the checks, the record's checks, the render and the smoke command. From: F-7, F-8, F-21. Changed in build: a third kind of entry, `hook.<name>.enabled=false`, for each hook that the git config itself defines, because git 2.55 runs such a hook whatever `core.hooksPath` is | user-delegated | intent |
| D-6 | What happens when a newer head makes the PR another person's during the run | The run fetches, asks `pr-own.sh` at the fetched commit, and moves the worktree only then, to that commit. On a change of side D-5 holds first, and `CONFIG_JSON` is read again by D-1, with each refusal that the launch has for it, malformed lanes included. The checks, the render and smoke commands, the run's tools and the sessions use it. The ticket with its tracker, the base branch and the record path with its folder stay as settled at the launch. The change is no stop. From: F-17, F-23 | user-delegated | intent |
| D-7 | How a blind session is held to its own files | A `PreToolUse` hook on `Read`, `Grep` and `Glob` in the session's own settings. It allows a path only when it resolves, links included, to the session's copy or its scratch folder, and denies everything else, a path that it cannot resolve included. It has `"onFailure": "block"`, so a hook that fails denies too. The session's `env` gets `CLAUDE_CODE_DISABLE_FILE_MENTIONS=1`, so every file is read through the file tools, where the hook sees it. `lane-permission-hook.sh` gets a mode for it, because that script resolves such paths already. `args` in `plain-review.sh` adds it, so each caller and each PR gets it. The Jira reads and the present deny list stay. From: F-9, F-22 | user-delegated | intent |
| D-8 | What a link of the PR becomes in the copy | A small text file that holds the link's target, through `core.symlinks=false` at the `checkout-index` in `tree`. From: F-9 | user-delegated | intent |
| D-9 | How the decision record stays out on a repo whose default branch has no config | By its name. `plain-review.sh run` leaves each file with the `--record` name, and the plan with the same start, out of the copy and the diff, in every folder, and prints no line about them. It does so only when the default branch has no config. The name counts only when it ends in `-decisions.md`. `run.sh` passes the names of its record and its plan for its own blind sessions too. The plans folder stays out as today. With no `--record`, nothing more is left out. A file that sessions load as instructions because of its folder is no record and no plan, whatever its name: it is shown, or named in the last line of the diff, like each other file of its folder. These folders are `skills`, `agents`, `commands`, `rules`, `output-styles`, `hooks` and `second-shift` of a `.claude/` folder at any depth, and `skills`, `agents`, `commands`, `output-styles` and `hooks` below a folder that holds a `.claude-plugin/`. From: F-6. Changed in build: the name alone let the author of a PR hide such an instruction file from every blind session | user-delegated | intent |
| D-10 | How a printed command holds a branch name | Through `printf '%q'`, as the present message at `run.sh:2140` does. The push command and the `update-ref` command take the full name `refs/heads/…` or `refs/remotes/origin/…`. `remote set-branches --add` and `remote set-head` take only short names, so `--` stands before the remote there. The pattern of `set-branches` keeps its `*` inside the quoted argument. From: F-10 | user-delegated | intent |
| D-11 | Which names the worktree commands of `run.sh` take | The full name `refs/remotes/origin/<branch>` as the start of a new worktree branch and in each merge, and `refs/heads/<branch>` in each fetch. An existing local branch keeps its short name in `worktree add` and `checkout`, because of D-13. This holds for each run, and the result for an ordinary branch is the same as today. From: F-12 | user-delegated | intent |
| D-12 | Whether the run starts a program that a base's MCP definition names by a relative path | Yes, as today, from the main checkout. The run does not leave such a server out. Git filters of the operator's own git config, such as Git LFS, run as well. Both are out of the ticket's scope. From: F-3, F-8 | user-delegated | intent |
| D-13 | What git does with a short and a full branch name | `worktree add <path> refs/heads/<branch>` gives a detached head. The short name of an existing local branch gives the branch, also beside a tag of that name. A short `origin/<branch>` beside a tag of that name fails or gives the tag. run: `git worktree add -q <path> refs/heads/pr; git -C <path> symbolic-ref -q HEAD` → no output, exit 1, with git 2.55.0 | codebase-derived | fact |
| D-14 | Whether the entries of D-5 work | Yes. With a relative `core.hooksPath` and a relative `core.fsmonitor`, no hook and no monitor ran at fetch, worktree add, status and merge. Without the entries both ran at each of them, `reference-transaction` and `post-index-change` included. A `claude -p` session passes the entries to its `Bash` tool. run: `GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null claude -p 'Run git config core.hooksPath' --allowedTools 'Bash(git config:*)'` → /dev/null, with Claude Code 2.1.358 | codebase-derived | fact |
| D-15 | Which means hold a blind session to its own files | The hook and `CLAUDE_CODE_DISABLE_FILE_MENTIONS` together. With that variable every file goes through the file tools, which the hook covers. The setting `permissions.blockReadsOutsideWorkingDirectories` still lets the session read each folder that the operator's own settings add. With the hook, each `Read`, `Grep` and `Glob` outside the two folders was denied, and each one inside worked. run: `claude -p --setting-sources user --settings '{"hooks":{"PreToolUse":[…]}}' --allowedTools Read,Grep,Glob` → 5 of 5 calls outside denied, 5 of 5 inside answered, with Claude Code 2.1.358 | codebase-derived | fact |
| D-17 | What a second start and a second read of the config get | The environment that the run was launched with. `run.sh` keeps `SECOND_SHIFT_CONFIG` and the `GIT_CONFIG_*` entries of its launch before it changes them. The second start of `--detach` and the second read of D-6 use these. So a copy that the run wrote never counts as the operator's own file, and the checks never get the entries of D-5. | user-delegated | intent |
| D-16 | Which present tests and tools this touches | `theirs-base` of `run-review-only-selftest.sh` expects an approve while the PR's config names its base. It gets the PR on the repo's own base instead, and a second case holds the refusal. `run-record-selftest.sh:190` and `run-verdict-selftest.sh:55-61` read printed commands. `review-replay-eval/lane-review.sh` lifts functions out of `run.sh` and must set each new global that they read. run: `grep -c 'lane-review.sh' plugins/review-toolkit/evals/review-replay-eval/replay.py` → more than 0. From: F-15, F-17, F-18 | codebase-derived | fact |

Options weighed:

- D-1: (a) No new mechanism: the rule of `own_config` (`plugins/dev-pipeline/tools/plain-review.sh:112`) for the run too — an edit that is not committed no longer counts; (b) the base alone — a repo that keeps its config out of git loses it; (c) the file on disk unless the PR changes it — the checkout can stand on any other branch. The agent (user-delegated) chose (a) because the blind sessions use the same rule already.
- D-2: (a) settle it first — the order of the script's first steps changes; (b) read the config twice and correct the values later — two configs can mix. The agent (user-delegated) chose (a) because one order is easier to prove than each correction.
- D-3: (a) the base's commands and a note on the PR — a PR that moves its check script is red here; (b) the PR's commands — the ticket says the base; (c) end the run with a message — a new stop. The agent (user-delegated) chose (a) because it keeps the ticket's text and adds no stop.
- D-4: (a) no fallback, and a better message — the operator runs one command once; (b) use the config of the PR's base — that branch can be the other person's. The agent (user-delegated) chose (a) because a message costs little and the config stays the repo's own.
- D-5: (a) No new mechanism: the environment, as the run already does for replace refs (`plugins/dev-pipeline/skills/run/run.sh:112`) — the checks need their own environment; (b) a flag at each git call — about 40 places, and a new call can forget it; (c) a shell function named `git` — it reaches no tool and no session. The agent (user-delegated) chose (a) because one place covers all. A hook that the git config itself defines can go off in the same place, or stay on and start a file of the PR through a relative command; the build chose (a) because the ticket says that no hook starts.
- D-6: (a) read the config again and keep the ticket, the base branch and the record path — the values of one run come from two reads; (b) end the run — a new stop; (c) start the run again from the top — the claim and the state folder are in the way. The agent (user-delegated) chose (a) because it is the smallest change with no stop. The kept values were read while the PR was the operator's own.
- D-7: (a) No new mechanism: the hook script of the lane sessions (`plugins/dev-pipeline/tools/lane-permission-hook.sh:47`) with one more mode — one short process for each read; (b) the setting `permissions.blockReadsOutsideWorkingDirectories` — the folders of the operator's settings stay open (D-15); (c) no user settings for the session — the operator's effort level and plugins are lost. The agent (user-delegated) chose (a) because it alone does what the ticket says.
- D-8: (a) a text file — the reviewer sees the target as the diff shows it; (b) leave links out — the reviewer does not see that a link exists. The agent (user-delegated) chose (a) because nothing of the change is hidden.
- D-9: (a) by the name that the caller gives — a record with another name stays visible; (b) the plans folder of the PR's base branch — a PR can then name the folder that the review does not see. The agent (user-delegated) chose (a) because only one record and one plan can be left out. For an instruction file with such a name: (a) No new mechanism: show or name it, as the folder list at `plugins/dev-pipeline/tools/plain-review.sh:373` did before — a record that is kept in such a folder stays visible; (b) leave it out by name — a PR can hide it; (c) leave the plan out only beside a record — a PR can add both files. The build chose (a) because no name may hide text that later sessions load.
- D-10: (a) `printf '%q'` and full names where the command takes them — an ordinary name looks as today, apart from the full name; (b) single quotes — a name can hold one. The agent (user-delegated) chose (a) because the script uses it already.
- D-11: (a) full names except for an existing local branch — two forms in one function; (b) full names everywhere — the worktree is then detached (D-13). The agent (user-delegated) chose (a) because the merge and the later push need the branch.
- D-17: (a) keep the launch environment and give it back — two places to get right; (b) detach before the config is read — the log folder is named after the ticket, which the config helps to read. The agent (user-delegated) chose (a) because the present order of `--detach` stays.
- D-12: (a) start it as today — the definition is the base's and the program file is the main checkout's; (b) leave out a server with a relative command — an argument can name a file too, so the rule would miss some and drop good ones. The agent (user-delegated) chose (a) because the ticket speaks of the definitions alone.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5 AC-6 AC-7

AC-1: in `run-review-only-selftest.sh`, with the main checkout on another person's PR whose config has other check commands, the base's commands run, the last session's config copy is the base's, and the run block names the base commit; an untracked `SECOND_SHIFT_CONFIG` wins over the base; an untracked config of the main checkout counts when the base has none; an uncommitted edit of a tracked config does not count and gives one log line; the MCP servers stay the base's; a base config that is not JSON ends with `env-config-unparseable`; with `--detach` the result and the run block are the same
AC-2: in `run-review-only-selftest.sh`, with a relative `core.hooksPath` and a relative `core.fsmonitor` in the main checkout's git config, and marker programs at those paths in the PR, no marker appears from the launch to the end of the run, in the main checkout, in the worktree or in a git call of the fake session, and a configured check still reads the clone's own `core.hooksPath`, with `--detach` too
AC-3: in `run-review-only-selftest.sh`, when another account pushes a head with hooks and other check commands while the run goes on, no hook marker appears at the move, the next checks are the base's commands, the last session and the render command get the base's config, and the run ends with a verdict
AC-4: in `plain-review-selftest.sh`, the settings that `args` prints hold the hook with the copy and the scratch folder and with `onFailure` on `block`, and `CLAUDE_CODE_DISABLE_FILE_MENTIONS`, with and without Jira, and a link of the PR is a regular file in the copy; in `lane-permission-hook-selftest.sh`, the new mode allows `Read`, `Grep` and `Glob` inside the two folders and with no path in the session's folder, and denies an absolute path, a `..` path, a `~` path, a pattern and a link that leave them
AC-5: in `plain-review-selftest.sh`, on a repo whose default branch has no config, `run --record` leaves the record and its plan out of the copy, the diff and the ticket text, in a folder other than `docs/plans`, with `--own-pr yes` and without it, and keeps a file whose name does not end in `-decisions.md`, and an instruction file with the name of the plan is shown or named
AC-6: in `run-record-selftest.sh` and `run-verdict-selftest.sh`, the printed push, `update-ref` and `set-branches` commands run as pasted with a branch name that holds a quote, a dollar sign or a leading dash, and each name stays one argument
AC-7: in `run-review-only-selftest.sh`, the `own` case keeps its settings, a hook of the clone runs at the worktree move, no `GIT_CONFIG_COUNT` is in the session's environment, and the config is the file of the main checkout

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The config of a `--review-only` run | decided (D-1) |
| S-2 | The order of the first steps of `--review-only` | decided (D-2) |
| S-3 | The note in the run block on changed check commands | decided (D-3) |
| S-4 | The refusal of a PR on another base | decided (D-4) |
| S-5 | The git environment of the run and its sessions | decided (D-5) |
| S-6 | A head that arrives during the run | decided (D-6) |
| S-7 | The read hook of a blind session | decided (D-7) |
| S-8 | The links in the copy of a blind session | decided (D-8) |
| S-9 | What `plain-review.sh run --record` leaves out | decided (D-9) |
| S-10 | The commands that `run.sh` and `plain-review.sh` print | decided (D-10) |
| S-11 | The worktree commands of `run.sh` | decided (D-11) |
| S-14 | The second start of `--detach` | decided (D-17) |
| S-12 | The programs behind MCP definitions and git filters | out-of-scope — the ticket names the definitions and the hooks alone |
| S-13 | The texts of the interactive review skills | out-of-scope — #1877 holds them |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with nine points and no criteria. spec-reviewer: three blockers and nine warnings on the two drafted slices. All were settled in the criteria. Plan questions: 2 points. Changed: 2 (D-7 with D-15, and the new D-17). Probe: ten guess-points. All were settled in D-1, D-2, D-3, D-5, D-6 and D-9, and the two on the ticket's text follow that text. Nobody could be asked in this intake.

Split: two slices of #1872. #1876 is the unattended run and the blind sessions. #1877 is the interactive reviews. No file is in both, and neither needs the other, so they can be built in either order. Neither is queued, because only the operator queues in this repo.

Explore: done. Read `run.sh`, `plain-review.sh`, `pr-own.sh`, the hook script and their suites. Tried hooks, full branch names, links and the reads of a session in throwaway repos. The ticket matches the outsider rules on running code. It adds no route and no right, and each choice narrows what a PR can bring into a run.

Fan-out: ran — 24 items, 18 of them on this slice, see Fan-out. The pool is partial: one of five lenses failed.

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Run: shared with the #1872 split — slices #1876, #1877
Lenses: provenance-trace opus 6 · hostile-pr-trial opus 6 · question-census failed · legitimate-work-walk opus 6 · premortem opus 6
Tally: rows added 12 · snapshot claims overturned 0 · questions added 0

The caller ran the workflow once and passed the pool on, because a subagent has no Workflow tool. The pool is `partial`. The lens `question-census` failed only on the format of its answer. It wrote two complete reports, and #1877 takes its counts from them.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | provenance-trace | The setup, the checks and the sessions of a `--review-only` run take one config from disk (`run.sh:188`) | new | became D-1 |
| F-2 | provenance-trace | The run derives its values from the config before it knows whose PR it is (`run.sh:229`, `:2146`) | new | became D-2 |
| F-3 | provenance-trace | MCP definitions come from the base already, and a relative program starts in the main checkout (`plain-review.sh:171`) | new | became D-12 |
| F-6 | provenance-trace | The run and its blind copies can disagree on the plans folder when the default branch has no config (`plain-review.sh:119`) | new | became D-1, D-9 |
| F-7 | hostile-pr-trial | More hooks than `post-checkout` run when a worktree is made, moved or read (trial) | new | became D-5, D-14 |
| F-8 | hostile-pr-trial | Turning hooks off leaves a file system monitor and git filters on (trial) | new | became D-5, D-12 |
| F-9 | hostile-pr-trial | The copy of a blind session holds links as links (`plain-review.sh:282`) | new | became D-7, D-8 |
| F-10 | hostile-pr-trial | Some printed commands do not hold a branch name as one argument (`run.sh:2021`, `:2062`) | new | became D-10 |
| F-12 | hostile-pr-trial | A tag can share the name of a branch, and the worktree commands use short names (`run.sh:2255`) | new | became D-11, D-13 |
| F-13 | legitimate-work-walk | Which check commands run depends on the branch of the main checkout (`run.sh:654`) | new | became D-1, D-3 |
| F-14 | legitimate-work-walk | A PR that adds the first config ends red from a checkout of the default branch today (`run.sh:737`) | new | became D-3, D-4 |
| F-15 | legitimate-work-walk | The base branch of the config also decides which PRs can be reviewed (`run.sh:2039`) | new | became D-4, D-16 |
| F-17 | legitimate-work-walk | The side of a PR can change during a run, and the config read at the launch stays (`run.sh:2515`) | new | became D-6, D-16 |
| F-19 | premortem | The base's command can name a script that the PR removed | new | became D-3 |
| F-20 | premortem | A repo with its config on another branch than the default one is refused | new | became D-4 |
| F-21 | premortem | A test that watches one hook misses the hooks of fetch and status | new | became D-5 |
| F-22 | premortem | The operator's own settings can add folders to a session | new | became D-7, D-15 |
| F-23 | premortem | A late switch of the config mixes two configs in one run | new | became D-2, D-6 |

### Snapshot

    The pool was handed over with the brief, so this was written after it. It holds the ticket, the operator's
    answers and the caller's own recommendations alone.

    | ID | Decision | Resolution |
    | --- | --- | --- |
    | 1 | Source of the run's config | The base commit, or an untracked file of the operator |
    | 2 | A PR that changes the check commands | The base's commands, and the report says so |
    | 3 | Hooks | Off for each git call of the run, in one place if possible |
    | 4 | Blind sessions | Try reads of the session's own folders only |
    | 5 | Quoting | The shell's own quoting and full ref names |
    | 6 | A new stop | None is allowed |
    | 7 | An ordinary run | It behaves as today |

</details>
