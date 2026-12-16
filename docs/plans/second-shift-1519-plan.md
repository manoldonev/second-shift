# Plan — frame-compare: crops through Chrome and Figma, the pending review, and the default check

## 1. The posting script accepts a frame-compare report

- [ ] 1.1 Cases for a frame-compare report: a new review with the attribution line alone, an existing review with its text unchanged, a finding that is not inline printed with no upload, a PR that has moved, a report with nothing inline (plugins/review-toolkit/scripts/post-pending-review-selftest.sh) [AC-14]
- [ ] 1.2 Accept the third report, post its findings as inline comments only, and place each line on the PR's head (plugins/review-toolkit/scripts/post-pending-review.sh)
- [ ] 1.3 State the third report in the script's header comment (plugins/review-toolkit/scripts/post-pending-review.sh)

## 2. The frame-compare skill

- [ ] 2.1 Write the page crop with `zoom` and the frame crop from the `get_screenshot` URL, both at 1 px per CSS px, and remove `screencapture` with its steps (plugins/design-toolkit/skills/frame-compare/SKILL.md)
- [ ] 2.2 Check the library default and prior art before a difference or a judgment gets its result, and keep the held-back rows in the chat report (plugins/design-toolkit/skills/frame-compare/SKILL.md)
- [ ] 2.3 Add the code line to the report, and ask for the destination: a PR comment, the pending review, or no post (plugins/design-toolkit/skills/frame-compare/SKILL.md)
- [ ] 2.4 Write the crop rows as a report, check it, and post it through the script (plugins/design-toolkit/skills/frame-compare/SKILL.md)

## 3. The docs

- [ ] 3.1 Describe the new capture routes and both destinations (docs/privacy.md)
- [ ] 3.2 Name the script in the design-toolkit to review-toolkit arrow (docs/namespaces.md)
- [ ] 3.3 Record the choices made in the build (docs/plans/second-shift-1519-decisions.md)
