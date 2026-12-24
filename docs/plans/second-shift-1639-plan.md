# Task plan — under jira the ticket line links to the Jira ticket

## 1. Prompts

- [ ] 1.1 The first build prompt of a jira run names the linked ticket line, the allowed sources of the site address and the inline-code line (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-1]
- [ ] 1.2 A jira run ends approved with the linked line that its prompt names, with the inline-code line and with the bare line (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-2]
- [ ] 1.3 Both build prompts and the review prompt of a two-round jira run ask for a link or inline code for every Jira key (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-3]
- [ ] 1.4 The prompts of a github run hold neither text and keep the github line, while those of the jira run hold both (plugins/dev-pipeline/skills/run/run-claim-selftest.sh) [AC-4]
- [ ] 1.5 Change item 4 of the build prompt, add the jira line of every build round and the sentence of the review prompt (plugins/dev-pipeline/skills/run/run.sh)

## 2. Readers of the ticket line

- [ ] 2.1 The launcher and the review skill's filter find the key in the linked and the inline-code line (plugins/dev-pipeline/skills/run/herdr-adapter-selftest.sh)
- [ ] 2.2 A review-only run finds the key in the linked and the inline-code line (plugins/dev-pipeline/skills/run/run-review-only-selftest.sh)

## 3. Texts

- [ ] 3.1 The tracker note of the manual review has the sentence on Jira keys (plugins/dev-pipeline/skills/review/SKILL.md)
- [ ] 3.2 The two tracker READMEs name the linked line and the inline-code fallback (plugins/dev-pipeline/tools/tracker/README.md, plugins/dev-pipeline/tools/tracker/jira/README.md)
