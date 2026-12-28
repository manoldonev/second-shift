# Decision record — #1817 A build is refused files that it may change, and has no stated way to delete one

Receipt: v8

## Summary

The permission hook of the build no longer takes a part of a quoted text for a path outside the worktree. The build prompt says how to delete a file. The hook allows a plain `rm` of files inside the worktree.

Open regions: OR-1, a lone slash and unclear quotes.

Provenance legend: `user-answered` = the operator chose. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region.

Open region legend: `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | How a build deletes a file | With `git rm`. When it is refused, with `rm` and then `git add` of the same path, as two calls. When `rm` is refused too, the build leaves the file and names it in the PR body as skipped. The prompt says that this is no edit through a shell and needs no script. The hook allows a plain `rm` of files inside the worktree, with the exclusions of AC-4: the `.claude/` subfolders, the settings files of `.claude/`, the run's record and plan, `.git`, and an option. A refused `rm` gets the present "not on this session's allowlist" reason, which says to skip it and name it, never the advice to use a script. A deny rule of the operator still wins. From: F-14, F-15, F-28. Departs from the ticket's requirement 3, as first written: it wanted one way that works when `git rm` is denied. Here it is an order of two commands, and the hook gets an allow. | user-answered | intent |
| D-2 | When a part of a command is a path outside the worktree | When its slash starts a word, and its first folder exists on the machine. A slash does not start a word after a closing bracket, a closing quote or a backslash. There are two exceptions. After a closing quote it starts a word when the quoted text is empty and starts a word itself, or ends with a space or another separator of code, as in `bash -c "cat "/x`. After an escaped space or another escaped separator it starts a word too, as in `bash -c cat\ /x`. A pattern that starts with the name of a real folder, such as `/home`, is still refused. From: F-10, F-11, F-26, F-30. Changed in build: the two exceptions are new, because without them a real outside path in code text lost the reason that AC-2 keeps. | user-delegated | intent |
| D-3 | What else the `rm` allow leaves out | What the present `chmod +x` allow leaves out: a word with `$`, a backslash, a backtick, `~`, a glob, a brace or a redirect, and a path that a link takes outside. A quoted `[id]` or `(group)` is no glob. For a link, both the place of the link and its target must be allowed, because `rm` removes the link itself. run: `sed -n 126,141p plugins/dev-pipeline/tools/lane-permission-hook.sh` → each operand is resolved, and "no quote, $, ~, glob, brace, backslash, redirect" is allowed | codebase-derived | fact |
| D-4 | Whether the change lets a refused command run | Only the plain `rm` of D-1. Each other command that no longer has the outside reason gets one of the later reasons, as the hook does now for a path with no round bracket. run: `rm "app/[id]/page.tsx"` → "is not on this session's allowlist". From: F-4, F-20, F-25 | codebase-derived | fact |
| D-5 | Whether the hook can go around a deny rule | No. A deny rule of the settings refuses the call before the hook is asked. The proof is a live session with the deny rule Bash(git rm *). run: `git rm b.txt` → "Permission to use Bash with command git rm b.txt has been denied.", and the hook wrote no log. From: F-13 | codebase-derived | fact |
| D-6 | Which builds get the sentence | Both forms of the build prompt, also `--handoff`. That build has no hook and no scratch directory, and the sentence needs neither. run: `sed -n 2068p plugins/dev-pipeline/skills/run/run.sh` → "a --handoff build runs after this process has exited, so no scratch dir is made". From: F-29 | codebase-derived | fact |
| D-7 | Present tests that must stay green | h1f, a path after `=`, h1g, a path inside `$( )`, and the h4g cases on `.claude/`. run: `bash plugins/dev-pipeline/tools/lane-permission-hook-selftest.sh` → "112 passed, 0 failed". From: F-22 | codebase-derived | fact |
| D-8 | A lone slash, and a quote that the hook cannot tell as opening or closing | OR-1. Owner: the operator, at the next sweep. | deferred | open |

Options weighed:

- D-1: (a) `git rm`, then `rm`, with an allow in the hook — adds one small allow, and keeps the deny rules of the operator; (b) No new mechanism: only the prompt text — loses the delete of a path with brackets, which stays refused; (c) a delete script from the scheduler — works on every machine, but goes around the deny rules of the operator. The operator (user-answered) chose (a) because each known machine denies only one of the two commands.
- D-2: (a) the start of a word and a real first folder — a pattern that starts with a real folder name is still refused; (b) ignore quoted text — a real outside path in quotes loses its reason, and the build is told to use a script that could reach it; (c) only a real first folder — fails for routes such as `(group)/users`, because macOS has `/users`; (d) the same as (a), and a slash also starts a word after quoted text that is empty or ends with a separator, and after an escaped separator — a folder name that ends with a space can still give a false refusal. The operator chose (a) at intake because it covers both examples and keeps the refusal of real paths; the build chose (d) because (a) alone breaks AC-2 for code text such as `bash -c "cat "/x`.

## Open Regions

| ID | Region | Disposition |
| --- | --- | --- |
| OR-1 | A slash with nothing after it, and a quote that can be an opening or a closing one | reversible-default-and-flag |

OR-1 default: a lone slash counts as an outside path only outside quotes, so `find / -name x` keeps its reason and `awk '/ /{print}' docs/a.md` does not get it. When the hook cannot tell the kind of a quote, it takes it as an opening one, so a real outside path keeps its reason. The intake session chose this default. To reverse it, change one function. No choice here lets a refused command run.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4 AC-5

AC-1: a command with an in-worktree path that is quoted or escaped and has `(group)`, and an `awk` and a `sed` pattern that starts with a slash, do not get the outside reason
AC-2: a real absolute outside path gets the outside reason in each of these forms: bare, in quotes, after `=`, inside `$( )`, inside code text such as `python3 -c`
AC-3: the build prompt, with and without `--handoff`, names `git rm`, then `rm` with `git add`, then the skip
AC-4: the hook allows `rm` of a plain and of a quoted bracket path in the worktree, and refuses it for each excluded place and for `-r`, with the reason that says to skip it
AC-5: the hook's selftest has a case for a route path with brackets and one for an `awk` pattern

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The refusal reason that a build session reads | decided (D-2) |
| S-2 | The delete order in the build prompt | decided (D-1) |
| S-3 | The `rm` allow of the hook | decided (D-1) |
| S-4 | A relative `../`, `~` or `$HOME` path to a place outside | out-of-scope — it is refused today with another reason, and the ticket does not ask for more |
| S-5 | The hook's arguments and output format | out-of-scope — the ticket changes neither |

## Checks

No ticket-specific checks. The configured checks cover this change.

## Intake steps

Requirements: a written ticket with four requirements. spec-reviewer: one blocker, closed by D-1, and one unclear rule, closed by D-2. The requirements became AC-1 to AC-5. The implementability probe ran on the finished record: five guess-points, settled in D-1, D-3 and OR-1.

Split: not split. One hook, one prompt sentence and their tests fit one PR.

Explore: done. Ran the hook on both examples and on more forms. Read the build prompt, the allowlist and the deny rules of this machine.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12. #1823 is being built on another machine and also edits the build prompt.

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: refusal-corpus opus 6 · shell-words-vs-hook-words opus 6 · delete-routes-by-permission-layer opus 6 · what-the-session-is-told-next opus 6 · premortem opus 6
Tally: rows added 5 · snapshot claims overturned 0 · questions added 1 (D-2)

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | refusal-corpus | 6 of 21 outside refusals on this machine had a target inside the worktree | not material | not material — supports the ticket |
| F-2 | refusal-corpus | `[id]` alone does not cause the error, `(group)` does | already-had | already had — D-2 |
| F-3 | refusal-corpus | `/bin/bash` and a `PATH=` value are refused as outside paths too | new | not material — a real outside path, and the ticket keeps that |
| F-4 | refusal-corpus | Without the outside reason the call is still denied | already-had | already had — D-4 |
| F-5 | refusal-corpus | After such a refusal the sessions went on and skipped the work | not material | not material — supports the ticket |
| F-6 | refusal-corpus | Three old refusals get another reason on the present hook | not material | not material — a note on old counts |
| F-7 | shell-words-vs-hook-words | Each bracket form is refused, also a quote that closes inside a path | already-had | already had — D-2 |
| F-8 | shell-words-vs-hook-words | Any quoted word that starts with a slash is refused, such as a `jq` or `sed` program | already-had | already had — D-2 |
| F-9 | shell-words-vs-hook-words | 17 forms of an outside path are not seen today, such as `../` | not material | not material — still refused, and out of scope |
| F-10 | shell-words-vs-hook-words | Dropping quoted text loses real outside paths | new | became D-2 |
| F-11 | shell-words-vs-hook-words | Reading words as the shell does still refuses the `awk` example | new | became D-2 |
| F-12 | shell-words-vs-hook-words | The `chmod` allow has its own word reader | already-had | already had — D-3 |
| F-13 | delete-routes-by-permission-layer | A deny rule decides before the allowlist and the hook | new | became D-5 |
| F-14 | delete-routes-by-permission-layer | This machine denies `rm`, and the machine of the ticket denies `git rm` | already-had | already had — D-1 |
| F-15 | delete-routes-by-permission-layer | `acceptEdits` does not approve a path with `[id]`, so a hook allow is needed | already-had | already had — D-1 |
| F-16 | delete-routes-by-permission-layer | `git rm` can delete a `.claude/` file, and file commands cannot | not material | not material — today's behavior of a granted command |
| F-17 | delete-routes-by-permission-layer | `git -C <dir> rm` runs although `git rm` is denied | not material | not material — a limit of the deny rule, reported to the operator |
| F-18 | delete-routes-by-permission-layer | `rm` leaves the deletion unstaged until `git add` | already-had | already had — D-1 |
| F-19 | what-the-session-is-told-next | The parentheses cause the false path | already-had | already had — D-2 |
| F-20 | what-the-session-is-told-next | The outside reason hides a second reason | already-had | already had — D-4 |
| F-21 | what-the-session-is-told-next | No prompt mode says how to delete a file | already-had | already had — D-1 |
| F-22 | what-the-session-is-told-next | h1f and h1g pin forms that must stay refused | new | became D-7 |
| F-23 | what-the-session-is-told-next | Three other suites assert the hook's messages | not material | not material — the messages stay |
| F-24 | what-the-session-is-told-next | Which refusal does the session see for a denied `git rm` | already-had | already had — D-5 |
| F-25 | premortem | The path is fixed and the build still cannot run the command | already-had | already had — D-1 |
| F-26 | premortem | A quoted outside path gets the script advice | already-had | already had — D-2 |
| F-27 | premortem | Plain `rm` as the only way fails on this machine | already-had | already had — D-1 |
| F-28 | premortem | The new line contradicts other sentences of the prompt | new | became D-1 |
| F-29 | premortem | The interactive build has no scratch directory | new | became D-6 |
| F-30 | premortem | Escaped brackets and `sed` patterns fail in the same way | new | became D-2 |

### Snapshot

    | ID | Decision | Resolution so far |
    | --- | --- | --- |
    | D-1 | How the hook tells a path from a part of a quoted text | open: read quotes, and count a leading / as a path only when its first folder exists |
    | D-2 | How a build deletes a file | open: git rm, and rm with an allow in the hook when git rm is refused; text only; or a script that the scheduler writes |
    | D-3 | Can the change let a refused command run | no: the hook only denies, except its Edit/Write and chmod +x allows, so a word it no longer reads as a path gets another refusal reason |

    Facts held:
    - Both ticket examples reproduce on 6b802891 with the hook run by hand: /items/loading.tsx and /^foo/{print} are read as paths.
    - lane-permission-hook.sh splits the command with tr at quotes, brackets, operators and =, then checks each word that starts with /.
    - Selftest cases h1f and h1g want a path after = and inside $( ) refused as withheld.
    - The build runs with --permission-mode acceptEdits and --setting-sources user,project,local, so the operator's deny rules apply.
    - The user settings on this machine deny Bash(rm *) and do not deny git rm. The machine of the ticket denies git rm.
    - build_allowlist grants Bash(git *) and Bash(bash $SCRATCH/*).
    - The build prompt names no way to delete a file, and forbids the build's own file edits in a scratch script.
    - #1823 is claimed on another machine and also edits the build prompt.

</details>
