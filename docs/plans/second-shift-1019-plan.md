# Task plan — the jira ticket line goes where the repo's PR template asks

## 1. Prompt and check

- [ ] 1.1 The ticket line passes under its own heading, under another heading, under none and as a list item; the prompt names the template's place and the fallback heading (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-1] [AC-2] [AC-4] [AC-5]
- [ ] 1.2 A body without the line, with an unfilled one, with the key alone and with only a longer key is sent back with the finding (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-2]
- [ ] 1.3 Change item 4 of the build prompt and the check (plugins/dev-pipeline/skills/run/run.sh)

## 2. Readers of the ticket line

- [ ] 2.1 The launcher and the filter taken from the review skill find the same keys on one set of bodies, and the filter has no lookaround (plugins/dev-pipeline/skills/run/herdr-adapter-selftest.sh) [AC-4] [AC-7]
- [ ] 2.4 The launcher opens the review when the run block quotes another ticket's line (plugins/dev-pipeline/skills/run/herdr-adapter-selftest.sh) [AC-7]
- [ ] 2.2 A review-only run finds the key under another heading and refuses a second key (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh)
- [ ] 2.3 Change the launcher, the review skill and the review-only reader (plugins/dev-pipeline/skills/run/herdr-adapter.sh, plugins/dev-pipeline/skills/review/SKILL.md, plugins/dev-pipeline/skills/run/run.sh)

## 3. Texts

- [ ] 3.1 The two tracker READMEs say where the line goes (plugins/dev-pipeline/tools/tracker/README.md, plugins/dev-pipeline/tools/tracker/jira/README.md)
