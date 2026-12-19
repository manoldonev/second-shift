# Plan — the lane review runs frame-compare in a headless browser

## 1. The armed review spawn

- [ ] 1.1 Add the run-servers cases: an armed run hands the review `--mcp-config` naming `lane-browser`, the browser and Skill grants, and the skill sentence with its facts; the build, pass 1 and the plain review get none; claude-design, no-frames and no-servers runs keep the old sentence and get none (plugins/dev-pipeline/skills/run/run-servers-selftest.sh) [AC-1] [AC-2] [AC-3] [AC-5]
- [ ] 1.2 Write the MCP config into the scratch dir before each armed review spawn and pass it as `--mcp-config`; add the review grants and the prompt sentence under the same condition (plugins/dev-pipeline/skills/run/run.sh)

## 2. The verdict contract

- [ ] 2.1 Keep the verdict-check and run-verdict selftests passing unchanged (plugins/dev-pipeline/tools/verdict-check-selftest.sh, plugins/dev-pipeline/skills/run/run-verdict-selftest.sh) [AC-4]

## 3. Docs

- [ ] 3.1 Document the frontend `servers` entry and the review's headless browser in live-render.md, and the browser in privacy.md (docs/live-render.md, docs/privacy.md)
