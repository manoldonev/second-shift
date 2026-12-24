# Plan: the second-shift plugin's suites keep only the cases that guard something

`O` = `plugins/second-shift/skills/onboard/tools`, `D` = `plugins/second-shift/skills/doctor/tools`,
`C` = `plugins/second-shift/templates/consumer`.

## 1. The consumer templates

- [x] 1.1 Cut the unclaim cases that another case proves, and keep each case on a label write (plugins/second-shift/templates/consumer/second-shift-unclaim-selftest.sh) [AC-2]
- [x] 1.2 Cut the thin-check cases that another case proves (plugins/second-shift/templates/consumer/second-shift-doctor-selftest.sh) [AC-2]

## 2. The doctor suites

- [x] 2.1 Cut the repeated extension cases, and keep each refusal (plugins/second-shift/skills/doctor/tools/check-extensions-selftest.sh) [AC-2]
- [x] 2.2 Cut the repeated filter and root cases (plugins/second-shift/skills/doctor/tools/scope-shadows-selftest.sh) [AC-2]
- [x] 2.3 Check one fixture with one launch, and keep each exit code and each FAIL line (plugins/second-shift/skills/doctor/tools/doctor-selftest.sh) [AC-2]

## 3. The onboard suites

- [x] 3.1 Put the retired keys in one fixture and cut the repeated argument and stream cases (plugins/second-shift/skills/onboard/tools/config-diff-guard-selftest.sh) [AC-2]
- [x] 3.2 Cut the detection variants that reach one branch (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-2]
- [x] 3.3 Replace the config-grill near-copies with tables, last (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-2]

## 4. Cuts

A line number is the line of the production file at the record commit.

| Suite | Case | Reason | What fails instead |
| --- | --- | --- | --- |
| C/second-shift-unclaim | C18 no shipped blockers label is DELETEd | duplicate | "C18 blockers present: exactly two DELETEs — only the run-state pair", which now checks the count and both names |
| C/second-shift-unclaim | C18 the CONFIGURED blockers label is not DELETEd | duplicate | the same C18 case: with two DELETEs, and both of them the run-state labels, no blockers label can be one |
| C/second-shift-doctor | retired: exit stays 0; latest: exit 0; latest: still exit 0; prefix: exit 0 | duplicate | "missing: exit stays 0". The script has one exit at its end, and `set -e` stops the suite on any other code |
| C/second-shift-doctor | retired: another missing plugin is still named, alone | duplicate | "retired: one line, the lockfile step" and "missing: names the plugin" |
| D/check-extensions | typo'd intake-contexts file | duplicate | "typo'd file -> UNKNOWN-EXTENSION fail closed": one comparison reads every name |
| D/check-extensions | retired config keys: the two "not read" cases | impossible | nothing: the script reads no config |
| D/check-extensions | EP-3 manifest lint survives | duplicate | "typo'd file -> UNKNOWN-EXTENSION fail closed" |
| D/scope-shadows | name filter: unshadowed plugin -> rc=1 | duplicate | "name filter second-shift -> other-marketplace row, rc=1" |
| D/scope-shadows | name filter: shadowed plugin -> rc=0 | duplicate | "name filter excludes the other-marketplace row of an unnamed plugin" |
| D/scope-shadows | DOCTOR_REPO_ROOT is actually read (another root) | duplicate | "DOCTOR_REPO_ROOT resolves the root with no --root flag" |
| O/config-diff-guard | the count beside each retired key, one fixture for each key | duplicate | the row of the key, "and nothing else is a delta". The five old names are rows on one fixture |
| O/config-diff-guard | "and it is the only delta" (paths) and "and no tracker.bot leaf blocks" | duplicate | "and the two are the only deltas" |
| O/config-diff-guard | --ack "" is reported unmatched | duplicate | "one --ack is one ack, even carrying a newline" |
| O/config-diff-guard | --ack --raw-output0, two checks | duplicate | "a '-'-leading ack survives jq's own option parser" |
| O/config-diff-guard | --waive with a value; a bare `--` | duplicate | "a bare unknown option is rejected, not silently skipped" |
| O/config-diff-guard | an array in front of an object; a multi-document draft; an empty file | duplicate | "two objects are an error, not a comparison against the first". One loop reads both files, which "a non-JSON draft is an error" proves |
| O/detect | name-unrelated topology candidate | duplicate | "name-unrelated sibling candidate" and "sibling not swallowed by a real monorepo branch": any candidate gives that value |
| O/detect | Case 3e, two checks (a bare-base-name BE sibling) | duplicate | "sibling candidate present alongside real workspaces", which finds a bare base name from a `-ui` repo |
| O/detect | workspaces evidence still reported despite pair candidate | duplicate | "workspaces listed" and "test-only workspaces still reported" |
| O/detect | pnpm pin in the source; yarn pin in the source, beside the --fix flag | duplicate | "unused pin pnpm@9.12.3+sha512.abc, no Corepack: the reason", and "yarn pin: the source, beside the --fix part" |
| O/detect | run: yarn and pnpm, double quotes; two pinned directories: run; an npm pin …: run; run: npm, yarn and pnpm, with no script | duplicate | "yarn and pnpm: double quotes" and the other command texts: the command is `run` plus the script name. "unused pin …" checks `run` for each manager |
| O/detect | run: maven root, gradle root, each with and without a wrapper; gradle backend/, wrapper; maven server/, no, old and own wrapper | duplicate | "maven root: test", "gradle root: test", "gradle backend/: test", "no wrapper: system mvn", "pwd-based subdirectory wrapper: system mvn", and "run: quoted directory names" |
| O/detect | odd names `a & b`, `hi!`, `a (b), c` | duplicate | "odd name it's": the same branch of `shell_path` |
| O/detect | two pinned directories: a shell gives corepack the pin; gradle beside, maven beside two pinned directories | duplicate | "two pinned directories: each joined command, as exact text", and "gradle + npm: test composed", "maven + yarn: test composed" |
| O/detect | unused pin `pnpm@^9` and `pnpm@latest` beside pnpm-lock.yaml | duplicate | "unused pin pnpm@9" and "unused pin pnpm@^9 …, no Corepack" |
| O/detect | unused pin beside yarn.lock: `pnpm@9.12.3+sha512.abc`, `pnpm@9.12.3` with no Corepack; beside package-lock.json: `pnpm@^9` with no Corepack; no lockfile: `yarn@4.10.3` | duplicate | "unused pin pnpm@^9 beside yarn.lock", "unused pin yarn@4.10.3+sha512.abc beside package-lock.json", "no lockfile: npm" |
| D/doctor | latest-lock | duplicate | "pinned-no-lines", on the same fixtures |
| D/doctor | follow-main-reg | duplicate | "newest-reg-main": the same registration and text |
| D/doctor | auto-known-on, auto-known-off | duplicate | "known-in-plugins-root" and "known-in-home" for on, "known-in-config-dir" for off |
| D/doctor | both-warns, two checks | duplicate | "newest-project" and "auto-unset" |
| D/doctor | "auto-project adds no off WARN", "an environment WARN does not name the hidden toggle", "FORCE_AUTOUPDATE_PLUGINS=1 leaves no off WARN", and "… adds no auto-update WARN" for an absent file, a malformed one, one with no second-shift entry and a string autoUpdate | duplicate | the case that asserts the line itself: the lines are arms of one `if` chain, so a run prints one of them |
| D/doctor | retired-lock, retired-settings, retired-local, retired-user, retired-record, two checks each | duplicate | "named everywhere: one WARN with every step" and "retired-old-pin" |
| D/doctor | retired-none | duplicate | none cut: "a repo that never names it gets no retired line" now reads the output of "green" |
| D/doctor | ctx-sections, three launches with one name | duplicate | none cut: one launch, and the second and third rows are "ctx-sections: an empty section" and "ctx-sections: an unknown section" |
| O/config-grill | the source word list: closure, both sentinels, the assertion, three mutants | wording; helper for the controls | nothing: it reads the words of the messages, and the controls read the reader |
| O/config-grill | "absent key, the default covers a nested .…", seven extensions | duplicate | "t2 webComponentGlobs: absent key, default matches nothing" compares the whole default list, and "a src/ React tree is covered" matches with it |
| O/config-grill | "probe member .…", ten extensions; "probe non-member" .ts and .js, two checks each | duplicate | "probe: webComponentGlobs not evaluated on a repo that renders nothing", which now compares the whole list. "no candidate detected → fires and says so" holds the check open with .astro |
| O/config-grill | the three deleted ids | impossible | nothing: no code emits them |
| O/config-grill | reviewers.default set → no grill finding on the key | impossible | nothing: the tool does not read the key |
| O/config-grill | leftover grillWaivers, three checks; no proposal offers a waiver | impossible; wording for the last | nothing: the tool does not read the key |
| O/config-grill | t5 -w member tsc; nodemon -w | duplicate | "t5 watcher: -w on a runner that defines it as watch (tsc)"; "t5 watcher: nodemon (lanes slot)" |
| O/config-grill | t5 -w non-member tsup, esbuild, parcel, karma | duplicate | "t5 -w non-member jest" and "t5 non-watcher: prettier -w": a runner that the list does not name |
| O/config-grill | t5 root: a script of a workspace is a note | duplicate | the row `npm run build --workspace web`: a script that is not there, beside an option |
| O/config-grill | the second label of each t5 loop: "quotes the call and names the manifest", "quotes the call only", "is quoted as the config holds it", "names the manifest", "says why", "keeps the present text", "quotes each unread part", "names that option", "quotes the call that watches", "the note names absent/ and broken/package.json" | duplicate | none cut: each row checks its ids and its text under its first label |
| O/config-grill | t5: the root note beside each row of a loop | duplicate | "with no call read, the root note keeps its text", "with absent/ and broken/package.json only, …", "also when the script is fine", "the root note says what was checked". `pytest` is a row of "is not read" |
| O/config-grill | t5 chain: a later finding quotes its part and names the root manifest; the missing script is named; the first part keeps the present text | duplicate | none cut: the texts are in the rows "a watcher in the last part", "a missing script in the last part" and "the first part keeps the present id" |
| O/config-grill | t8: pin absent, broken, none, yarn@^4: one note, four checks | duplicate | none cut: one launch, and "t8: pin absent, broken, none and yarn@^4: one note each" compares the four ids |
| O/config-grill | t6 gradle root, wrapper, globs and system gradle; t6 gradle backend/, system gradle | duplicate | "t6 gradle backend/: the entry through its wrapper" and "t6 maven root". The start of the command is the `run` of detect.sh, which "run: gradle backend/, no wrapper" checks |
| O/config-grill | t6 frontend, none: three rows | duplicate | the three package-lock.json rows: npm is the default |
| O/config-grill | the build.gradle half of each pom.xml and build.gradle pair: + frontend, Kotlin and Groovy, source sets, resources, only Kotlin, no tests | duplicate | the pom.xml half: the count takes the directory and not the build tool |
| O/config-grill | t6 a root vitest beside a frontend with jest vitest, two rows | duplicate | the two rows with jest: every runner but vitest takes the same globs |
| O/config-grill | t6 joined, `yarn test \| tee out.log`, two checks | duplicate | "t6 joined, yarn test \|\| true": the same pattern |

## 5. Guards

Each broken line was in the worktree for one run of the suite and was then restored. Lines of one file
that fail different cases were broken in the same run. `detect` and `config-grill` have no line: the
first drafts and the second advises, and neither refuses, writes or grants anything.

| Production file | Broken line | Case that stays and failed | Cuts it proves |
| --- | --- | --- | --- |
| C/second-shift-unclaim.sh | after 140: a third `release_one` on the blockers label | C18 blockers present: exactly two DELETEs | both C18 cuts |
| C/second-shift-unclaim.sh | 95: the queue label falls back to `.tracker.labels.blockers[0]` | C18 blockers present: exactly two DELETEs, and no other case | the CONFIGURED blockers label |
| C/second-shift-unclaim.sh | 95: the queue label falls back to `epic` when blockers are configured | C18 blockers present: exactly two DELETEs, and no other case | no shipped blockers label |
| C/second-shift-doctor.sh | after 39: `exit 1` | the suite stops at "missing: exit stays 0" | the four exit cuts |
| C/second-shift-doctor.sh | 24: no `continue` | retired: one line, the lockfile step | retired: another missing plugin |
| D/check-extensions.sh | 46: the count stays 0 | typo'd file; undeclared companion-pack file | the two duplicate cuts |
| D/scope-shadows.sh | 83: no `select(wanted($p))` | name filter second-shift -> other-marketplace row, rc=1 | unshadowed plugin |
| D/scope-shadows.sh | 92: no `wanted("second-shift")` | name filter excludes the other-marketplace row | shadowed plugin |
| D/scope-shadows.sh | 59: no DOCTOR_REPO_ROOT | DOCTOR_REPO_ROOT resolves the root | DOCTOR_REPO_ROOT is actually read |
| D/doctor.sh | 301: no `is_retired "$p" && continue` | named everywhere: one WARN with every step; retired-old-pin | the five retired-* cases |
| D/doctor.sh | 332: no `continue` after the "latest" lines | pinned-no-lines; newest-reg-main; known-in-plugins-root, known-in-home, known-in-config-dir; newest-project; auto-unset | latest-lock, follow-main-reg, auto-known-on, auto-known-off, both-warns |
| O/config-diff-guard.sh | 63: an unknown option is skipped | a bare unknown option is rejected | --waive, `--` |
| O/config-diff-guard.sh | 87: `jq -e 'type == "object"'`, not slurped | two objects are an error | the three stream cuts |
| O/config-diff-guard.sh | 106: no `--` before the acks | a '-'-leading ack survives | --raw-output0 |
| O/config-diff-guard.sh | 106: the acks joined and split on newlines | one --ack is one ack; it suppresses neither path | --ack "" |
| O/config-diff-guard.sh | 147: all of `tracker` retired | a tracker key beside the retired block is still protected | the tracker.bot count |
| O/config-diff-guard.sh | 150: all of `paths` retired | paths.plansDir beside the retired paths.runtimeData is still protected | the paths counts |
