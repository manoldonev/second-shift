# Task plan: two suites that fail by chance, and the output of a red suite

## 1. The install-topology guard

- [x] 1.1 Add a case that runs the guard on a scratch tree with one red suite (scripts/check-workflows-selftest.sh) [AC-1] [AC-2]
- [x] 1.2 Print the whole log of a red suite, and count `✗` as a mark of a failing case (tools/install-topology-selftest.sh)
- [x] 1.3 Say in the docs that the whole log follows, and name `✗` (docs/testing.md)

## 2. The sweep suite

- [x] 2.1 Give the four sessions of `p-flow` different ages (plugins/audit-toolkit/skills/sweep/tools/sweep-selftest.sh)
- [x] 2.2 Run a scratch copy that waits for the next second before `f-3`, with the old and the new code

## 3. The page-facts suite

- [x] 3.1 Wait until the fake window has no open timer, in place of 20 ms (plugins/design-toolkit/skills/frame-compare/page-facts-selftest.sh)
- [x] 3.2 Run a scratch copy with fake timers of 30 ms, with the old and the new code
