# Plan — the intake bot-wrapper recipe picks one dev-pipeline record

The record's test intent exempts AC-1, AC-2 and AC-3: the resolver and its failure branch are prose
in split.md, and review checks the jq. No task carries an AC id.

## 1. Bot writes recipe

- 1.1 Rewrite split.md's "Bot writes" note: take the main checkout from the absolute git common dir, pick the local, then project, then user dev-pipeline record, newest lastUpdated first, and print no path when that record is disabled (plugins/intake-toolkit/skills/intake/split.md)
- 1.2 Add the failure branch: name the lookup that failed, make no bot write, print each skipped write as its gh command, and wait for pasted slice numbers on a skipped slice creation (plugins/intake-toolkit/skills/intake/split.md)
- 1.3 Confirm receipt.md's sizing step still points at the one recipe and restates no jq (plugins/intake-toolkit/skills/intake/receipt.md)

## 2. Checks

- 2.1 Probe the jq against local, project, user, disabled and sibling-checkout records in the scratch directory, and run the rule-3 grep (none committed)
