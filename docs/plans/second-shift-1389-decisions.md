# Decision record — #1389 The check-config list and the skip grep miss JVM build files and JUnit 4 @Ignore

Receipt: v6

## Summary

The review input lists an edit to a Maven, Gradle or Checkstyle file as an edit to check configuration. It also lists an added `@Ignore` annotation as an added skip. The manual review skill names the same files and the same annotation. Both sections stay advisory.

Open regions: none.

Provenance legend: `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof.

## Decision Ledger

| ID | Decision | Resolution | Provenance | Kind |
| --- | --- | --- | --- | --- |
| D-1 | Where a listed file matches | At the repo root and in any subdirectory. A file pattern matches the whole file name. A directory pattern matches whole path segments and every file below. So `backend/pom.xml` is listed, and `pom.xml.bak` and `mypom.xml` are not. | user-delegated | intent |
| D-2 | Which JVM files are listed | Exactly the files and directories in the ticket's Proposal. The wrapper scripts `mvnw` and `gradlew`, and `buildSrc/`, are not added. The ticket does not name them. | user-delegated | intent |
| D-3 | What the `@Ignore` pattern matches | The whole annotation name, with or without an argument. `@IgnoreX`, `@IgnoreIf` and `@JsonIgnore` do not match. The `@Ignore` of `kotlin.test` and TestNG does match, because it also skips a test. An import line and the qualified `@org.junit.Ignore` do not match. | user-delegated | intent |
| D-4 | What changes in the manual review skill | Step 5 of `plugins/dev-pipeline/skills/review/SKILL.md` names the new files in its check-configuration item. It names `@Ignore` beside `@Disabled` in its skip item. Departs from the ticket's Proposal: "Add `@Ignore` to the skip grep". The row also adds it to the skill. | user-delegated | intent |
| D-5 | Where the test goes | Extend the `[I10]` stack-neutral case in `run-rows-selftest.sh` and its `build-polyglot` build in `run-selftest-lib.sh`. The case covers every listed pattern, a root and a nested path, and the names that must not match. | user-delegated | intent |
| D-6 | Where the two patterns live | In the function `review_input` of `run.sh`, one `grep` under each section heading. The ticket's line numbers are stale. The only other copy is step 5 of the review skill. run: `grep -rlE 'pytest\\?\.ini\|@Disabled' plugins docs/*.md` → `review/SKILL.md` and `run/run.sh` only | codebase-derived | fact |
| D-7 | Overlap with open work on `run.sh` | The branch of #1493 changes neither pattern, nor the `build-polyglot` line. #1512 had pushed only its record at intake. #1388 was still in intake. After those merge, the build checks again that both patterns and `build-polyglot` are still there. run: `gh pr diff 1570 \| grep -cE '^[-+].*(@Disabled\|build-polyglot)'` → 0 | codebase-derived | fact |

Options weighed:

- D-1: (a) any depth, whole names — covers a `backend/` module, touches only the review input; (b) the repo root only — misses the side-by-side layout that the epic names; (c) a plain substring — also lists names such as `pom.xml.bak`. The agent (user-delegated) chose (a) because the epic supports builds in a subdirectory.
- D-2: (a) the ticket's list only — an edit to a wrapper script or to `buildSrc/` stays unlisted; (b) also the wrapper scripts and `buildSrc/` — lists more build edits, goes beyond the ticket. The agent (user-delegated) chose (a) because it is the ticket's scope, and a later addition is one pattern.
- D-3: (a) the whole name — misses Spock's `@IgnoreIf` and `@IgnoreRest`; (b) the prefix `@Ignore`, the style of `@Disabled` — also lists unrelated names such as `@IgnoreExtraProperties`; (c) only files that import `org.junit.Ignore` — needs a parse of the whole file, and misses Kotlin and TestNG. The agent (user-delegated) chose (a) because the ticket asks for one annotation, and an unrelated name is noise.
- D-4: (a) both items of step 5 — two short prose edits; (b) only the check-configuration item — the manual review then misses `@Ignore`. The agent (user-delegated) chose (a) because the skill gives the same checks as the scheduler.
- D-5: (a) extend the existing case — adds no scheduler run to a suite that takes about 4 minutes; (b) a new case with its own build — isolates the JVM files, costs one more run on every sweep of that suite. The agent (user-delegated) chose (a) because the case already proves other stacks.

## Open Regions

No open regions. Every decision in scope is settled.

## Test intent

ACs: AC-1 AC-2

AC-1: a build that edits each listed JVM file, some at the root and some in a subdirectory module, gets every path under "CI or check configuration edited", and `pom.xml.bak` is not there
AC-2: a build that adds `@Ignore` and `@Ignore("reason")` gets both lines under "Added skips / forced-green lines", and added `@JsonIgnore` and `@IgnoreExtraProperties` lines are not there

## Surface Inventory

| ID | Surface | Disposition |
| --- | --- | --- |
| S-1 | Review input: "CI or check configuration edited" | decided (D-1) |
| S-2 | Review input: "Added skips / forced-green lines" | decided (D-3) |
| S-3 | Step 5 of the manual review skill | decided (D-4) |

## Checks

- `env -u CLAUDE_CODE_SESSION_ID SKIP_STRESS=1 bash plugins/dev-pipeline/skills/run/run-rows-selftest.sh`

## Intake steps

Requirements: a written ticket with no acceptance criteria block. Intake added AC-1 and AC-2 from the ticket's Proposal. spec-reviewer: no blocker, 5 small gaps, all resolved in rows. The operator was not present, so the agent made the calls as `user-delegated`. The probe ran in full and found no guess-point.

Split: not triggered. No epic label and one deliverable.

Explore: done. Read `review_input`, step 5 of the review skill and the `[I10]` cases. Ran a draft of both patterns on root, nested and near-miss names with BSD grep.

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
