# Task plan: the no-archeology lint reads plugin markdown, the schema and the workflow templates

## 1. Lint scope

- [ ] 1.1 Add selftest cases for a hit in skill markdown, in the schema and in a workflow template, for markdown in the excluded directories, and for a script under an eval directory (scripts/check-no-archeology-selftest.sh) [AC-1]
- [ ] 1.2 Widen the lint's scope and exclude the markdown by directory name (scripts/check-no-archeology.sh)

## 2. Sweep

- [ ] 2.1 The existing real-tree case holds the repo to the widened scope and its baseline (scripts/check-no-archeology-selftest.sh) [AC-2]
- [ ] 2.2 Remove the five ids (schema/second-shift.config.schema.json, plugins/second-shift/templates/consumer/second-shift-unclaim.yml, plugins/dev-pipeline/tools/tracker/github/README.md, plugins/review-toolkit/agents/scope-completeness-reviewer.md)
- [ ] 2.3 Remove the origin stories (plugins/intake-toolkit/skills/intake/split.md, plugins/review-toolkit/skills/reviewer-baseline/SKILL.md, schema/second-shift.config.schema.json)
- [ ] 2.4 Add the data rows for the lines that stay and raise the selftest's own row (scripts/no-archeology-baseline.tsv)

## 3. Scope texts

- [ ] 3.1 State the new scope in the lint's header, the baseline's header and the repo conventions (scripts/check-no-archeology.sh, scripts/no-archeology-baseline.tsv, CLAUDE.md)
