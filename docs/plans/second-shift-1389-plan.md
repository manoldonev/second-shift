# Plan — JVM build files and `@Ignore` in the review input

## 1. Review input

- [ ] 1.1 Extend the stack-neutral case: each listed JVM file at the root and in a module is listed, and the near-miss names are not (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-1]
- [ ] 1.2 Extend the same case: added `@Ignore` lines are listed, and longer annotation names, an import and the qualified name are not (plugins/dev-pipeline/skills/run/run-rows-selftest.sh) [AC-2]
- [ ] 1.3 Make the `build-polyglot` fake build add the files that 1.1 and 1.2 read (plugins/dev-pipeline/skills/run/run-selftest-lib.sh)
- [ ] 1.4 Add the JVM files to the check-configuration pattern and `@Ignore` to the skip pattern (plugins/dev-pipeline/skills/run/run.sh)

## 2. Manual review

- [ ] 2.1 Name the JVM files and `@Ignore` in step 5 (plugins/dev-pipeline/skills/review/SKILL.md)
