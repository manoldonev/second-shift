# Finding a past record

A lane run commits its decision record and its task plan here. Each release clears the
`*-decisions.md` and `*-plan.md` files of the merged tickets, so the folder holds only the records
merged since the last release. Git keeps every one of them.

The commands need a full clone. In a shallow one, run `git fetch --unshallow origin` first.
`<path>` is `docs/plans/<file>`.

1. List every record that ever existed:

   ```bash
   git log --no-renames --diff-filter=A --format= --name-only -- docs/plans | sort -u
   ```

2. Find the records of ticket `<n>`, with each commit that added, changed or cleared them:

   ```bash
   git log --no-renames --format='%h %cs %s' --name-status -- 'docs/plans/*-<n>-*'
   ```

3. Read a record at the merge commit:

   ```bash
   git show <merge sha>:<path>
   ```

4. Read the last version of a cleared record:

   ```bash
   git show "$(git log --no-renames --diff-filter=AM --format=%H -1 -- <path>)":<path>
   ```

5. Read the first version. `<pr>` is the number at the end of the merge commit's subject:

   ```bash
   git fetch origin refs/pull/<pr>/head
   git log --no-renames --format=%H origin/main..FETCH_HEAD -- <path> | tail -n 1
   git show <that sha>:<path>
   ```

The merge commit is a squash, so it holds only the last version of a record. The first version is
the intake record: what was decided before the build started. A row that differs between the two
changed during the run. The PR's comments hold the review verdicts.
