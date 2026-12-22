# Plan — a check whose path holds a space keeps its whole path in the grant

## 1. The word rule of run.sh

- [ ] 1.1 Test the exact rules a build gets for checks whose program or leading `NAME=value` holds a quoted or escaped space, and that `"my api/gradlew" -p "my api" build` is granted and `"my other/tool" x` is not (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-1] [AC-2] [AC-4]
- [ ] 1.2 Test that the rules of checks with no quoted or escaped space in the leading words are the same text as before (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-2]
- [ ] 1.3 Read quotes and escapes in `first_word` and `env_led` (run.sh)

## 2. The form that onboarding drafts

- [ ] 2.1 Test that the Maven, Gradle, npm, yarn and pnpm commands and `run` hold the double-quoted path with no backslash, that a shell passes the directory as one word, and that a name with `$` still reaches the program as one unexpanded word (plugins/second-shift/skills/onboard/tools/detect-selftest.sh) [AC-3]
- [ ] 2.2 Test that the proposed test runner commands hold no backslash and the direct `npx` command holds `cd "my app"` (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-3]
- [ ] 2.3 Quote a directory name in one function, and take the quoted name from `run` in the grill (detect.sh, config-grill.sh)

## 3. The JVM check of the grill

- [ ] 3.1 Test that a check that calls `"my api/gradlew"` or `"my server/mvnw"` gives no T7 finding (plugins/second-shift/skills/onboard/tools/config-grill-selftest.sh) [AC-5]
- [ ] 3.2 Accept a closing quote after the Maven or Gradle word (config-grill.sh)
