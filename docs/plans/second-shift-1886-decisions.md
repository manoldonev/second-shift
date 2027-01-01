# Decision record — #1886 Review of another person's PR: more spellings of a file name count, and a repo reviewer that the PR changes does not start

Receipt: v8

## Summary

Three steps of a review of another person's PR also know a settings or instruction file when its name is spelled with one of eleven characters that a disk opens as plain letters. `review-lead` starts no reviewer of `reviewers.add` when the PR changes the folder that holds its definition. All of it is text and two printed commands in four skills.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or a trial, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Which places change | Only those where a file of the PR can act as a setting or an instruction. They are the question before a checkout, the printed look of `review-lead` and `pr-preflight`, the rule on a changed `qa-context.md`, and the start of a reviewer of `reviewers.add`. No script and no workflow changes. From: F-3, F-7, F-8, F-9, F-10, F-14 | user-delegated | intent |
| D-2 | When a path counts under another spelling | When its plain reading is the file. One sentence says it, as a `LOCKSTEP` block in the review skill, `pr-preflight` and `frame-compare`: "A path also counts by the name that it has when you read U+017F as `s`, U+212A as `k`, U+00DF and U+1E9E as `ss`, and U+FB00 to U+FB06 as the letters that they join. Upper and lower case do not matter." From: F-1, F-5, F-11, F-20, F-27 | user-delegated | intent |
| D-3 | How the question before a checkout finds such a path | The list stays as it is, with `core.quotePath=false`. After the list, the skill gives the command under this table. It prints the lines to read by D-2. Exit 1 means that there is none. Exit 2 is a list that cannot be read, by the present rule. The sentence of D-2 stands after the list of files that make the question due. It covers each item there, the links and the named scripts too. From: F-9, F-22 | user-delegated | intent |
| D-4 | What the printed look gives a person | The printed command becomes `git -c core.quotePath=true diff --name-only …` in both skills. One sentence follows: "Look also at each path in which git prints `\305\277`, `\342\204\252`, `\303\237`, `\341\272\236` or `\357\254`: a disk can open such a character as plain letters." Here each such path gets the look, whatever it spells. | user-delegated | intent |
| D-5 | What counts means for `qa-context.md` | The present rule for a changed file applies, with its question and its base version. It holds for `qa-context.md`, a file that it points at, and a doc, skill or script that the run follows. After a yes, the head's version is read at the path as the list has it. The short preflight of `frame-compare` gets the block of D-2 too. Its config and token tables do not change (D-9). From: F-10, F-24 | user-delegated | intent |
| D-6 | When a reviewer of `reviewers.add` does not start | For a PR from someone else, `review-lead` runs the command under this table before it selects one. When the command prints a line, it selects no reviewer of `reviewers.add` in this review. Each one that it would have selected gets an entry on the `Not reviewed:` line. After a path, it is `<area>: not checked, the branch of this PR changes the repo's own reviewers`. The comparison starts at the commit that the review reads its context from, so it also counts what another base branch of the PR adds, as the question before a checkout does. After `cannot be read`, also with the commit `none`, it is `<area>: not checked, the changes of this PR against the base branch could not be read`. Step 4c gets this as its fourth case, with no change of the verdict. When it prints nothing, they start as today. Another file that such a reviewer loads, such as a skill, its project memory or a `CLAUDE.md`, stays text under review by the present sentence in `prContext`. The first row on `reviewers.add` in `docs/extension-points.md` gets one sentence on this. From: F-14, F-15, F-16, F-17, F-23, F-29, F-30 | user-delegated | intent |
| D-7 | Which criteria get no test | AC-2 and AC-3. Both are instruction text of a skill that no script reads. An intake that nobody attends may exempt such text. The cold probe doubts both exemptions, because a command or a question depends on the text. The operator can settle that with a word. The commands of AC-1 and AC-4 get a case each, in a present suite that already takes text from that skill. | user-delegated | intent |
| D-8 | Whether the sentence and the command of D-3 work | Yes. The command gives the same nine of fifteen names in zsh and bash, and with the grep of macOS. In ten live sessions on two models, each name with such a character was matched to its file, or left out when it reads as another name. run: `LC_ALL=C grep -anE <the characters of D-3> changed` → `.mcp.json`, settings and skill names with such a character, and no line for `docs/日本語.md`, `docs/Документ.md` and `docs/été.md`. From: F-2, F-19 | codebase-derived | fact |
| D-9 | Whether another spelling of the config or a token table reaches `frame-compare` | No. It reads both with `git show '<sha>:<path>'` by the plain name. Tried in a repo that holds only another spelling of the file. run: `git show 'HEAD:.claude/settings.json'` → `fatal: path '.claude/settings.json' does not exist in 'HEAD'` | codebase-derived | fact |
| D-10 | What the command of D-6 finds | In fourteen throwaway repos, in bash and zsh: an edited, added or renamed definition, a linked `.claude`, folder or file, a link that points elsewhere, and a folder under another spelling. It prints nothing for ordinary sources, for `.claude/settings.json` for a deleted definition, and for a history with two merge bases, where git prints a warning. For the commit `none` it prints `cannot be read`. run: `python3 -I defs-trial.py <folder> run defs3.sh` → `ok` for each. From: F-25 | codebase-derived | fact |
| D-11 | What the blind sessions load from the PR's files | No MCP config, on Claude Code 2.1.358. Tried in a folder with its own `.mcp.json`. run: `claude -p … --setting-sources user --strict-mcp-config` → no server. With `--mcp-config <file>` → only the given server. With `--setting-sources user,project,local` → the server of the folder | codebase-derived | fact |

The command of D-3:

```bash
LC_ALL=C grep -anE $'\305\277|\342\204\252|\303\237|\341\272\236|\357\254[\200-\206]' <your scratch dir>/changed
```

The command of D-6:

```bash
(cd "$(git rev-parse --show-toplevel)" && git diff -z --name-only --no-renames '<context sha>...HEAD' > "<scratch dir>/paths" && while IFS= read -r -d '' f; do
  if [ "$f" -ef .claude ]; then echo "$f"; elif [ -e "$f" ] && [ -e .claude/agents ]; then find -L .claude/agents -samefile "$f"; fi
done < "<scratch dir>/paths") 2>/dev/null || echo 'cannot be read'
```

Options weighed:

- D-1: (a) the places where a file of the PR can act — the lists for a reader and the blind copy keep today's comparison; (b) each place that compares a name, the scripts of a run included — a new script command, a rule in perl and a second one in jq, for lines that change no result of a review; (c) close the ticket — the question before a checkout can miss a file that it exists for. The agent (user-delegated) chose (a) because only there the gain is more than a line in a list.
- D-2: (a) the plain reading, as a sentence — eleven characters, no script, no match on a name that reads otherwise; (b) each path with such a character, whatever it spells — shorter, but a German file name then raises the question, and a session that cannot ask makes no review at all; (c) Unicode case folding in a helper, without invisible characters — covers more disk types for a new mechanism. The agent (user-delegated) chose (a) because it adds no stop to a PR without such a file.
- D-3: (a) keep the list and add one `grep` — the session need not find the characters by eye; (b) let git print numbers — the names then differ from the saved listing of the head; (c) the sentence alone — enough in the trials, but the list can be long. The agent (user-delegated) chose (a) because the question comes before any file is on the disk.
- D-4: (a) each path with such a character — one more look for a person; (b) the plain reading of D-2 — a person must translate numbers into letters. The agent (user-delegated) chose (a) because a person reads the numbers at once.
- D-5: (a) the present rule — no new question and no new text on what follows; (b) always the base version, with no question — rows that run a script of the checkout are then lost. The agent (user-delegated) chose (a) because a path that reads as the file is a change of the file.
- D-6: (a) No new mechanism: the reviewer is not selected, and the present `Not reviewed:` line (`plugins/review-toolkit/skills/review-lead/SKILL.md:1164`) says why — its area has no reviewer of its own in this review; (b) a shipped reviewer works by the definition of the base branch — a new argument, a new prompt and a reviewer without its own tools; (c) a look at the paths alone — misses a linked folder. The agent (user-delegated) chose (a) because it is one rule, needs no list of characters and changes no workflow.
- D-7: (a) no test for the two texts — a check would only prove that a file holds words; (b) a check of the words — `docs/testing.md` forbids it. The agent (user-delegated) chose (a) because of that rule.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2 AC-3 AC-4

AC-1: the command that stands in the review skill, run on a saved list, prints each line that holds one of the eleven characters and no line for `docs/日本語.md`, `docs/Документ.md` or a plain path, and exits 1 on a list with none
AC-2: exempt — instruction text for a person in two skills, which no script reads (D-7)
AC-3: exempt — instruction text of two skills, which no script reads (D-7)
AC-4: the command that stands in `review-lead`, run in a throwaway repo, prints a line for a changed file in `.claude/agents/`, and for a changed file that this folder reaches through a link. It prints `cannot be read` for a commit that is not there. It prints nothing when only other files changed, `.claude/settings.json` included

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | The question `Check out PR #<n>?` | decided (D-3) |
| S-2 | The look before a checkout that two skills print | decided (D-4) |
| S-3 | The rule on a changed `qa-context.md` | decided (D-5) |
| S-4 | The start of a reviewer of `reviewers.add` | decided (D-6) |
| S-5 | The `Not reviewed:` entry for such a reviewer | decided (D-6) |
| S-6 | `Review policy edited`, the signs of a run and the blind copy | out-of-scope — they start nothing, and the reviews read each changed file |

## Checks

- `bash scripts/check-lockstep-pairs.sh`

## Intake steps

Requirements: unattended. This record replaces an earlier one that the calling session found too big for its gain. The ticket text was rewritten to the smaller scope, with four criteria. Plan questions: 2 points. Changed: 1 (D-6, D-10). Too small: 1, on the other files that a reviewer loads, which the present rule covers (D-6). Probe: four points. Two changed D-3, D-6 and AC-4. Two doubt the exempt lines, and D-7 keeps them.

Split: not triggered. One PR on the text of four skills.

Explore: done. Read the four skills and `docs/extension-points.md` at the merged state of #1880 and #1881. Tried both commands, the sentence and the MCP flags in throwaway folders. None of 1011 commits of `main` has a path outside ASCII, and none changes `.claude/agents/`.

Fan-out: ran — 30 items, see Fan-out

Dup-scan: no candidates at or above threshold 12

Post-merge scan: no post-merge AC

Sizing: opus

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source

Knowledge source: none declared

## Fan-out

Lenses: disk-name-equivalence opus 6 · site-inventory opus 6 · reviewer-definition-path opus 6 · operator-cost-on-past-prs opus 6 · premortem opus 6
Tally: rows added 7 · snapshot claims overturned 0 · questions added 0

The calling session ran the workflow once and passed the pool on.

| ID | Angle | Claim | Tag | Disposition |
| --- | --- | --- | --- | --- |
| F-1 | disk-name-equivalence | On APFS, 11 characters outside ASCII open a name made of ASCII letters (sweep of each character) | new | became D-2 |
| F-2 | disk-name-equivalence | Git pathspecs, `tr` and awk fold fewer letters than the disk (`plain-review.sh:311`) | new | became D-8 |
| F-3 | disk-name-equivalence | The blind copy holds such a name of the MCP config (`plain-review.sh:338`) | new | became D-1, which leaves the copy as it is |
| F-4 | disk-name-equivalence | `case_clashes` does not report such a pair (`plain-review.sh:362`) | new | not a row — the blind copy is out of scope |
| F-5 | disk-name-equivalence | Other disk types open other names, and HFS+ ignores 16 invisible characters | new | became D-2, and a limit in the ticket |
| F-6 | disk-name-equivalence | A comparison with `-ef` needs the file on the disk (`plain-review.sh:109`) | new | became D-3 |
| F-7 | site-inventory | The places in `plain-review.sh` that compare names (`plain-review.sh:311-403`) | new | became D-1 |
| F-8 | site-inventory | `policy_edited` and `outsider-signals.sh` look at names too (`run.sh:932`, `outsider-signals.sh:52`) | new | became D-1 |
| F-9 | site-inventory | The look before a checkout works from a saved list (`review/SKILL.md:79`) | new | became D-1, D-3 |
| F-10 | site-inventory | The preflight and `frame-compare` look in a list from the API (`pr-preflight/SKILL.md:35`) | new | became D-1, D-5 |
| F-11 | site-inventory | `design-toolkit` has no way to a script of dev-pipeline (`plain-review-tools.sh`) | new | became D-2 |
| F-12 | site-inventory | Other lookups take a fixed name from the base or the disk (`plain-review.sh:93`) | new | not a row — they do not search the files of a PR |
| F-13 | reviewer-definition-path | A run never starts a reviewer of `reviewers.add` (`run.sh:1212`) | not material | not material — the change is in `review-lead` alone |
| F-14 | reviewer-definition-path | `code-review.mjs` passes only the name of such a reviewer (`code-review.mjs:437`) | new | became D-1, D-6 |
| F-15 | reviewer-definition-path | The start of the session decides which definition runs, and an interactive one reads edits | new | became D-6 |
| F-16 | reviewer-definition-path | A name that is not registered ends on the `Not reviewed:` line (`code-review.mjs:443`) | new | became D-6 |
| F-17 | reviewer-definition-path | A session takes other definitions only at its start (`claude --help`) | new | became D-6 |
| F-18 | reviewer-definition-path | A definition can go into the prompt of an existing agent | new | not a row — a weighed option of D-6 |
| F-19 | operator-cost-on-past-prs | The question before a checkout would have come up 0 times in 1024 PRs | new | became D-8 |
| F-20 | operator-cost-on-past-prs | A rule on every name that the disk opens adds no match on past PRs | new | became D-2 |
| F-21 | operator-cost-on-past-prs | No past PR here is from another human | not material | not material — no count of this repo can show it |
| F-22 | operator-cost-on-past-prs | The list alone is enough to find such a name | new | became D-3 |
| F-23 | operator-cost-on-past-prs | `pr-own.sh` decides whose PR it is (`pr-own.sh:24`) | new | became D-6 |
| F-24 | operator-cost-on-past-prs | The rules on a changed `qa-context.md` do not ask whose PR it is (`pr-preflight/SKILL.md:26`) | new | became D-5 |
| F-25 | premortem | A rule with `-ef` finds nothing before the files are on the disk | new | became D-10, where the files are on the disk |
| F-26 | premortem | The plans folder is left out by the same pathspecs | new | not a row — the blind copy is out of scope |
| F-27 | premortem | Some characters stand for two letters | new | became D-2 |
| F-28 | premortem | CI runs on Linux, where such a name opens nothing (`ci.yml:21`) | new | not a row — the two cases use a text list and links |
| F-29 | premortem | An agent is registered by its frontmatter name, from any file below the folder | new | became D-6, which looks at the whole folder |
| F-30 | premortem | A doubt about the owner counts as another person's PR (`review-lead/SKILL.md:21`) | new | became D-6 |

### Snapshot

    The pool and the recommendations were handed over with the brief, so this was written after them. It holds only what the first ticket text stated.

    Register:

    - One way for all places to find a file under every name that opens it: open.
    - Whether the question before a checkout can know such a name: open.
    - How a reviewer of the repo works by the definition of the base branch: open.
    - What happens to such a reviewer that the base branch does not have: open.
    - The operator's own PR and a branch with no PR: as today.

</details>
