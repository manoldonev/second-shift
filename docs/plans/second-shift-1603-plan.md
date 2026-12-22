# Plan — CI token permissions and the design handoff sanitizer

## 1. CI token permissions

- [ ] 1.1 Add the permissions check to the workflow suite, with rejected and accepted sample workflows (scripts/check-workflows-selftest.sh) [AC-1]
- [ ] 1.2 Give the workflow a top-level read-only block and the aggregate job an empty one (.github/workflows/ci.yml)

## 2. Sanitizer

- [ ] 2.1 Add the sanitizer suite: hostile inputs, stability, detection, content that stays (plugins/design-toolkit/skills/design-faithful/lib/sanitize-selftest.mjs) [AC-2] [AC-3] [AC-4] [AC-5]
- [ ] 2.2 Run the new suite from the directory's runner (plugins/design-toolkit/skills/design-faithful/lib/design-lib-selftest.sh)
- [ ] 2.3 Repeat the removal until the text is stable, and derive the detection from it (plugins/design-toolkit/skills/design-faithful/lib/sanitize.mjs)

## 3. Documentation

- [ ] 3.1 Name what the sanitizer removes now (plugins/design-toolkit/skills/design-faithful/README.md)
- [ ] 3.2 Name both runners of the `*-selftest.mjs` files (tools/run-selftests.sh, docs/testing.md)
