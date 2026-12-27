# Task plan — a short GitHub release page

## 1. Check on the pull request

- [x] 1.1 Cases: a good row, a wrapped row, two rows, `none`, another form, an empty text, a text that is too long, a line outside a block, a bad older commit (`scripts/check-changelog-trailer-selftest.sh`)
- [x] 1.2 The shared reader of the trailer text (`scripts/changelog-lib.sh`)
- [x] 1.3 The check refuses a migration in another form and shows an example and the repair (`scripts/check-changelog-trailer.sh`)

## 2. Release page

- [x] 2.1 Cases for the four parts of the page and for the release PR body; cases on removed output go (`scripts/derive-release-selftest.sh`)
- [x] 2.2 The script writes the four parts, and the release PR body shows the same What to do part (`scripts/derive-release.sh`)

## 3. Lint command of this repo

- [x] 3.1 A red trailer check makes the lint command red (`scripts/committed-config-selftest.sh`)
- [x] 3.2 The lint command runs the trailer check (`.claude/second-shift.config.json`)

## 4. Docs

- [x] 4.1 The new form and the new page (`docs/releasing.md`, `CLAUDE.md`, `.github/workflows/release-publish.yml`)
