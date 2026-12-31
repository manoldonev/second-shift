# Receipt — the last stage of `/intake`

Read by `/intake-toolkit:intake` only. The Receipt is intake's **one** writer of
`.claude/pipeline-state/<issue>-ledger.md`, the record a pipeline run launches from. The record survives
worktree cleanup, the scheduler lints it before it claims the ticket, commits it as the lane
branch's first commit, hands it to the BUILD session — its `D-n` rows binding, its `## Fan-out` and
`## Knowledge source` context — and reads its checks and
design frames from that commit. It runs per ticket — on a split, per slice, the file named for the
slice.

A receipt covers its whole ticket, because the PR that is built from it closes the ticket. No row
gives a part of the ticket to a later build. When one does, write no receipt and return the ticket to
Split (`SKILL.md`, "When Split runs").

`${CLAUDE_PLUGIN_ROOT}` is intake-toolkit here; the lint and the scan ship beside `plan-interview`
in this same plugin.

## The exit gates, in order

Run these before writing, in this order. Each runs once per ticket or slice, except that gate 3
runs again for a row a later step adds or changes. The plan questions, the probe and the check of the
retry answers run after the write ("Question the plan", "Probe the record", "Check the retry answers").

### 1. Post-merge scan

A written ticket never went through the Requirements interview's AC question. Scan its ACs for any
that can only be observed after the merge — the next run's transcript, a production metric, a later
deploy. The lane review fails such an AC on every PR, since no diff satisfies it.

For each one, ask the operator whether it is a post-merge check (recommendation: yes, when nothing
in the diff could show it). On a yes, the answer authorizes the tracker write: move the item out of
the ACs into the body's `## Post-merge checks` section yourself, as the next `PM-n` (create the
section after the ACs if there is none), and change nothing else — on github
`gh issue view <issue> --json body`, edit, `gh issue edit <issue> --body-file <file>`; under jira,
the description. Record a `user-answered` row either way: moved, or kept as an AC the gate will
score. No such AC → nothing to ask and no row.

### 2. Duplicate scan

The receipt is the last thing written before a ticket can be queued, so it is the last place a
duplicate is caught cheaply:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/plan-interview/tools/dup-scan.sh" --issue <issue>
```

- **`0`** — nothing at or above the threshold. Record nothing; a clean scan is not a decision.
- **`10`** — ranked candidates. Judge each yourself and record one ledger row per candidate: the
  same work (fold this ticket into it, and say so), overlapping but distinct (sequence it if they
  touch the same files — a candidate carrying the *claimed* label is already being built), or
  unrelated. A sibling slice of the same split, queued after its own receipt, is related by
  construction, not a duplicate. **Never close a ticket on this output.**
- **`2`** — the scan could not run. Hard-stop: report the rc and the reason. Write no receipt and
  queue nothing; the operator fixes it and re-runs `/intake-toolkit:intake <issue>`. There is no
  proceed-with-a-flag variant: a flag in a local receipt is read by no claimant, while a queue label
  would still advertise the ticket as eligible.

Under `tracker.type: jira` it prints a not-applicable line and exits `0` — no queue label, no
corpus.

### 3. Amend the ticket

The review's first pass grades the diff against the ticket body and its comments, and no record
row clears its finding. Where a comment and the body disagree, the body wins. So a departure that
only the record states blocks every review round.

Read each `intent` row. Compare it with the whole ticket body (the ACs, the Scope bullets and all other
text) and with each requirement that a comment states. A `user-delegated` row that differs from that
text is no departure that the operator chose: a delegation does not cover it (`interviewing-baseline`,
rule 6). Ask that question once more, or in an unattended intake do what rule 6 says, before you go
on. The two cases of code that runs, below, are the exception. Where a `user-answered` or `ticket-sourced` row chose a behavior that differs from that text,
mark the row as a departure if it is not marked yet. When the text is in the body,
rewrite it in place so that it states the chosen behavior. Keep the id and the position of that
text. When the text is in a comment, never edit the comment: add one sentence at the end of the
body that names the comment's author and states the chosen behavior. Change nothing else in the
body. The row's departure sentence keeps the original text.

**A limit on input that the work does not control** (`interview.md`, "Input that the work does not
control") goes into the criterion itself, also when it departs from no text of the ticket. Do this for
each `user-answered` or `ticket-sourced` row that holds such an answer. The criterion then:

- names the forms that the operator confirmed;
- says what happens to every other form, in each direction that the operator answered;
- says that this is an accepted limit and not a defect.

Keep the rest of the criterion. When the criterion promises every form, the limit replaces that promise,
and the row is marked as a departure. A `user-delegated` row never puts a limit into the ticket.

**The refusal of an outsider** (`interview.md`, "What an outsider can do") goes into the ticket as one new
criterion, with the drafted text that the operator approved or left to you with "your call". Its id is
above the highest one of the ticket, its parent and its sibling slices. A ticket with no criteria gets an
`## Acceptance Criteria` section with this one. The row of the refusal is never a departure, so "your
call" covers it, and you do not ask it again. When a criterion asked for a protection that any caller can
satisfy, the departure is the operator's own answer on that protection. Mark that row, and correct the
criterion in place from it.

**The safe option for code that runs** (`interview.md`, "Code that runs") goes into the ticket too, also
when "your call" or an unattended intake took it. Do not ask that question again. Where the ticket's text
asks for the code or the workflow that the row turns down, rewrite that text as above, so that the ticket
asks for the safe option alone. The `user-delegated` row gets no departure sentence. It keeps the
original text in plain words, and the report names the edit.

The operator's choice of the departure or of the limit, and their answer on the refusal, authorize the
write, as in the post-merge scan. For the safe option, the rule above is enough. On github:
`gh issue view <issue> --json body,comments`, edit the body, `gh issue edit <issue> --body-file <file>`.
Under jira, edit the description. No departure, no such limit, no such refusal and no text that asks for
the refused code → no edit.

A later step that adds or changes an operator-chosen row or such a safe option ("Question the plan", "Act on the report",
"Check the retry answers", "Lint it") runs this gate again over that row, and then lints again.

## Write the receipt

The shape, the grammar of each section and every empty form are `interviewing-baseline`'s ("The
Decision Ledger" and "The intake receipt"), and the notes under the template hold only what it does
not say; write the highest version the lint knows (`ledger-lint.sh --receipt-version`).

```
# Decision record — #<issue> <title>

Receipt: v8

## Summary

<2-4 sentences: what the ticket changes.>

Open regions: <each OR-n and its default, in a few words; or "none">.

Provenance legend: `user-answered` = the operator chose. `user-delegated` = the operator gave the choice to the agent. `codebase-derived` = a fact from the code or the docs, with its proof. `deferred` = not decided yet, under an open region. `ticket-sourced` = the operator decided in a linked ticket comment, or the linked parent or sibling ticket states it.

Open region legend: `pause-and-ask` = the build stops and asks. `reversible-default-and-flag` = the build uses the stated default.

## Decision Ledger
## Open Regions
## Test intent
## Surface Inventory
## Checks
## Design frames        (on a repo whose config sets design.provider)
## Intake steps

Requirements: <the route and what it did — requirements.md, "Outcome for the receipt"; then the plan questions — "Question the plan">

Split: <not split and why, not triggered and why, or the slices — split.md>

Explore: <what you explored — explore.md>

Fan-out: <ran, with its item count; or the skipped/failed form — explore.md>

Dup-scan: <the scan's result>

Post-merge scan: <the ACs moved, or none>

Sizing: <opus or sonnet — the weight you decided>

<details>
<summary>Intake evidence: knowledge source and fan-out</summary>

## Knowledge source
## Fan-out

</details>
```

The readers are the operator who merges and the reviewer who reads the rows. Put their needs
first. Write no decision counts in the Summary. A build edit can change the provenance of a row,
and then the counts are false. The Summary never states a rule more broadly than its row does.
In each legend, define only the values that the record uses. Put a blank line between two step lines. Without it, GitHub shows
the seven steps as one paragraph. Open the `<details>` fold after the last step line, and close it
after the Fan-out section. Do not close the fold inside Knowledge source, because the lint refuses
an unindented line there.

Write the whole record in plain technical English:

- One instruction or one fact per sentence. Max 25 words per sentence.
- Active voice. Simple tenses. Use the same word for the same thing every time.
- No semicolon chains and no chained dashes. Split them into sentences.
- Use articles (a, the). Do not use noun clusters longer than three words.
- Technical names stay as they are: paths, flags, commands, and ids such as D-3 and OR-1.

- **Decision Ledger** — write the Decision cell as a short question or noun phrase. Write one
  decision per row: each extra row is one more row for the review to score. End every
  `codebase-derived` cell with its evidence.
- **Open Regions** — write the `OR-n default:` blocks as a list when there is more than one default.
- **Surface Inventory** — write the Surface cell in at most 10 words. Write an `out-of-scope` reason
  in one sentence.
- **Checks** — start from the repo's verification recipe (its CLAUDE.md, the config's `commands.*`)
  and list only what the configured lanes would miss — the selftest the ticket touches, a script its
  ACs name — one command per line; or the empty form. Then compare each check that the build will
  get, the record's and the configured ones, with the ticket's text, the rows, and each edit that the
  record leaves to a person. A check is wrong when no build can make it green and also do what these
  ask for. Example: a check that refuses each change under a folder in which an AC asks for a file.
  Narrow your own check, for example with an exclusion, or drop it. When a configured check or the
  ticket's text is on the wrong side, ask the operator. Compare again after each later change of a
  check, a row or the ticket's text: a build cannot change its checks, so the run stops on such a one.
- **Design frames** — on a `design.provider` repo, walk the handoff with the operator: one row per
  screen and state the ticket renders, with the frame, and agree each row's `must-show` now (the
  element that proves the right state rendered — the empty-state copy on an empty row, not the page
  title every state shares). Under `claude-design`, when a frame's file is not on the base branch
  yet, tell the operator that it must be there before the launch. When the
  ticket carries a Claude Design link and no file is named as a frame yet, as on a restart over
  existing slices, ask the question of `SKILL.md`, "Design handoffs", first. Under `figma`, or with no
  provider, write no row for a Claude Design screen.
- **Fan-out** — write each claim cell in one sentence, with its pointer. Write each disposition cell
  in max 15 words. **On a slice:** list only the items
  Explore sorted to this slice, add a `Run:` line naming the shared run
  (`Run: shared with the #<parent> split — slices #a, #b, #c`), and embed the shared snapshot. When
  the ticket came back to Split from the Interview, the `Run:` line also names the pre-split run
  this one superseded (`; supersedes the pre-split run on #<parent>`).
- **Test intent** — draft each `AC-n` line from the AC's own text. **Every `exempt` line is the
  operator's**: put it to them as a question, record the answer as its own `intent` row, and only
  then write the line, citing that row. Never write one silently. **An unattended intake** follows
  `interviewing-baseline`, "Test intent".

## Question the plan

The probe asks where a builder would have to guess. This step asks what is most likely wrong. It runs
once per ticket or slice, after the write and before the probe, so the probe reads each changed row. It
runs also when the ticket has no AC block and when the intake is unattended. It does not run when the
record has no `D-n` row.

Only the operator skips it. The brief of another session does not count as the operator's word.

Write two files to your scratch folder:

- the ticket body, as the tracker holds it now;
- a copy of the record that ends before the `<details>` fold:
  `sed '/^<details>$/,$d' .claude/pipeline-state/<issue>-ledger.md > <scratch folder>/<issue>-record.md`

Dispatch `intake-toolkit:plan-questioner` via `Task`. The task message holds the two paths and nothing
else: no interview, no fan-out, no report of another check. It answers with at most three numbered
points, or with `NONE`. Never inline it, and never repeat a run that failed. An answer that was cut
short counts with the points that it holds.

### Settle each point

Settle each point yourself, before the probe runs. Run the check that the point names, or a cheaper one
that settles the same point, when that is cheap and changes nothing outside a scratch folder. Only the
output of a command, an opened source line or the official documentation of the tool proves or refutes a
point. An argument alone leaves a doubt.

- **Refuted**: that evidence shows that the point is wrong.
- **Too small**: the point is true, but it changes nothing in what gets built, or the plan already
  covers or accepts it.
- **Proven**: that evidence contradicts the plan, or shows the bad result that the point names.
- **Doubt**: neither proven nor refuted, and not too small if it were true.

An answer of the operator is a `user-answered` row, or a `ticket-sourced` row that cites the operator's
comment.

| Point | The operator is there | An unattended intake (`interviewing-baseline`, "Test intent") |
| --- | --- | --- |
| Refuted, or too small | Drop it and count it. Do not ask. | The same. |
| Proven, on a fact or on a choice that was left to you | Correct the row in place, with the proof. | The same. |
| Proven, on an answer of the operator or on the ticket's text | Ask the question once more, with the proof beside the earlier answer. The second answer stands. | The ticket waits ("A point that waits" below). |
| Doubt | One question, also when the operator answered that row before. The first option keeps the plan as it is. | Write the doubt down and go on. |

- **A correction that departs from the ticket, or that needs a decision of the operator**
  (`interviewing-baseline`, rule 6), makes the point one on the ticket's text.
- **The operator keeps the plan against the proof** → the row says so, with the proof, so that the
  build and the review see it. **The operator keeps the plan on a doubt** → the row stays as it is.
- **A proven point on a ticket sentence that no row holds** gets a row for the answer.
- **A changed row** → correct everything that rests on it: its bullet, the other rows, the `AC-n` lines
  of Test intent, the checks and the Summary. For a row that the operator changed, run "Amend the
  ticket" again.
- **A doubt in an unattended intake** → the row stays as it is and gets one sentence that names the
  doubt and what would settle it. Put it before a departure sentence or the evidence that must end the
  cell. When no row holds the point, the sentence stands on the `Requirements:` line.
- **A point about something that would be open to everyone, or about an old leak near the change**,
  follows `interview.md`, "What an outsider can do", also when it is a doubt in an unattended intake. An
  old leak goes to the operator in the chat only. It counts as too small, and the record gives no place.

### A point that waits

In an unattended intake, a proven point on an answer of the operator or on the ticket's text makes that
ticket wait. Other tickets and slices go on.

- The row becomes `deferred` with Kind `open`, under a `pause-and-ask` region. A ticket sentence that no
  row holds gets such a row. Its bullet keeps the operator's earlier words, the proof, the options and
  the recommendation.
- At least one Surface Inventory row cites that `D-n` as `decided` or `contract`. When none does, add
  one that says what the answer decides. Without it the lint passes, and the run starts before the
  answer.

The lint then refuses the receipt, and "A receipt that waits for an answer" below says what follows.

### Record it on the `Requirements:` line

Say how many points came and what happened to them. Each point has exactly one of these: changed, with
the row ids; kept by the operator, with the row ids; refuted; too small; doubt; waiting. Example:
`Plan questions: 3 points. Changed: 1 (D-n). Refuted: 1. Doubt: 1.`

Say it also when the answer was `NONE`, when it was cut short, when the operator skipped the step
(`skipped by the operator`), and when the step did not run or gave no usable answer, with the reason.
Then go on: none of these stops the intake. Never write that the plan was checked or is right.

## Probe the record

The build reads the record, not your context. So the probe reads what the build reads. It runs
whenever the ticket has an AC block. A ticket with no AC block gets no probe, and its
`Requirements:` step line says so and why. A silent skip is the failure this rung exists to catch.

Dispatch `intake-toolkit:implementability-probe` via `Task`. Hand it the path of the finished
record and the ticket body. Hand it nothing else: no interview, no findings from this session, no
issue thread. It only works blind: what the elicitation left in your context is exactly what the
cold implementer will not have. It returns guess-points, and it reports the record against the
ticket's criteria. No `Task` tool → say on the `Requirements:` step line that the probe was
skipped and why. Never inline it.

### A partial report

The report is not final while the harness marks it partial or it holds an `unverified` item.
Resume the same probe with SendMessage. When the harness marked the report partial, tell the probe
that its report was cut short and to finish the whole report. Otherwise name each unverified item
in the message and tell the probe to finish those items. Resume at most 2 times. Then ask the operator to accept the report as
partial or to resume again, and recommend a resume. A session with no SendMessage makes no resume
and asks the operator at once.

Record a partial round only on the operator's word, on the `Requirements:` step line. Each item
still `unverified` in a report the operator accepts becomes its own `OR-n` with disposition
`pause-and-ask`. A ticket AC that the accepted report does not list counts as `unverified`. Never
guess the status of an unverified AC line or guess-point.

### Act on the report

Act on its output before the lint runs. The operator chose a change or a departure when an
`intent` row records it as `user-answered` or `ticket-sourced`. A `user-delegated` row does not show
that choice (`interviewing-baseline`, rule 6).

- A build-blocking guess-point → ask the operator and record the answer as a row, or declare an
  `OR-n`.
- A criterion reported absent → ask the operator. Recommend an `AC-n` line drafted from the
  ticket's text ("Test intent" above). Record the answer: the id on the `ACs:` line with its
  `AC-n` line, and a row for any decision it needs. Or declare an `OR-n`.
- An `AC-n` whose meaning changed and the operator did not choose the change → ask the operator,
  recommending the ticket's meaning. Record the answer as a row and write the `AC-n` line to match
  it, or declare an `OR-n`.
- An `AC-n` whose meaning the operator changed → its Test intent line states the chosen behavior
  under the ticket's id, and its row is marked as a departure.
- Any other guess-point:
  - the answer is the operator's → a question, and a new ledger row;
  - the answer is knowable from code → resolve it and record a `fact` row;
  - the answer is genuinely undecided → a declared `OR-n` with a disposition.
- A reported departure that the operator chose → mark its row as a departure if it is not marked
  yet. Do not ask it again.
- A reported departure that the operator did not choose → ask the operator, or declare an `OR-n`. The
  probe lists one that only a `user-delegated` row records as a `[human]` guess-point.

A row is marked as a departure when its Resolution ends with a `Departs from AC-n:` or a
`Departs from the ticket's <part>:` sentence (`interviewing-baseline`, "Departures").

The probe runs once per ticket or slice. Only the resumes of a partial report repeat it. It never
blocks without an operator question.

## Check the retry answers

Do this last, on the finished record, after the probe's answers are in it and before the lint. It
runs with or without a probe. For each route that owes retry answers (`interviewing-baseline`,
"Retry answers"), read its contract row beside every other row and every ticket sentence that names
its status codes, its claim or its lease. A clash often sits across several rows.

1. **A failure with no answer** → resolve it from the code, or ask the operator.
2. **A clash** → ask the operator. A clash is a response that invites a retry, beside a retry that is
   refused although the work was not done. A response invites a retry when it is 429, 502, 503 or
   504, when its text says to try again, or when no answer came. Example: a 502 after a failed
   create, and then 409 `already_submitted` for every save in the next 5 minutes.

A refusal that itself says to try again is still a refusal: a 502 whose every retry gets 503 is a
clash. A retry that runs the work again is not refused, even when the work fails again. Two refusals
are not a clash: one that truthfully says that the work is done, and a 429 that follows a 429.

Write the answer into the contract row. Correct every other row, and every `AC-n` line of
`## Test intent`, that says otherwise: the build's tests prove those lines. Then read that route's
rows and `AC-n` lines once more. When the operator keeps a clash, the row says so, and you do not ask
again. A lint fix that changes one of these answers runs this check again.

## Lint it

```bash
bash "${CLAUDE_PLUGIN_ROOT}/skills/plan-interview/tools/ledger-lint.sh" \
  --receipt .claude/pipeline-state/<issue>-ledger.md
```

The scheduler runs the same lint before it claims and refuses a receipt that fails, so a red lint
here is a run that will not launch. The lint prints each refusal with its remedy. Three rules it
cannot check:

- **Provenance** — when it refuses an `intent` row's provenance, ask the decision, or reclassify
  the row honestly; never edit the Kind cell to clear the lint.
- **Surface inventory** — the empty form is for work that renders nothing, not a way to clear the
  section. It is wrong when the change adds an interface that other code calls or parses: that is a
  `contract` row. The lint checks a contract only where you marked one.
- **Test intent** — re-read the ticket's AC block: the lint cannot see an id you left off the
  `ACs:` line. It also cannot tell wording from behavior, so judge each `exempt` line
  against the row it cites. The row must record the decision on that very line, not
  another subject. A `user-delegated` row covers a line about behavior only when the operator gave
  that very choice to you.

Fix and re-lint until it is clean. There is one exception, for a question that
only the operator can settle.

**A receipt that waits for an answer.** An unattended intake leaves a question that a delegation does
not cover as a `deferred` row under a `pause-and-ask` region (`interviewing-baseline`, rule 6). It leaves
a proven point of the plan questions on the operator's answer or the ticket's text in the same way
("A point that waits"). An attended intake does so too, for example after a second "your call" on something that would be open to everyone. A
surface that this question decides keeps `decided (D-n)` or `contract (D-n)`. The lint refuses the
receipt until the answer is in, and that is right: the run must not launch before it. Never mark
the surface `out-of-scope` to clear the lint. Such an intake may hand over a receipt whose only
refusals are of that kind. It names each refusal in the report and sets no sizing label. The
operator settles the question before the launch: the row becomes `user-answered` with Kind `intent`,
its bullet gets the choice, and the region goes. For a point of the plan questions, the `Requirements:`
line changes from waiting to changed or to kept by the operator. When the answer changed the plan,
correct everything that rests on the row and run "Amend the ticket" again. The session that writes the
answer lints again and sets the label.

## After it lints clean

Only now, the tracker writes the exit owns (github; under jira there are no labels — the launcher
sizes and queues):

- **Sizing.** Label the ticket or slice `opus` or `sonnet`, your judgment of its weight:
  `gh issue edit <issue> --add-label <opus|sonnet>`. When the write fails, do what `split.md`
  says under "Tracker writes". If it already carries the other label and the interview changed its
  weight, remove that one in the same call; otherwise leave an existing label alone.
- **A slice's queue label.** A parallel slice, and the first slice of a sequential split, gets the
  queue label now — never before its receipt lints clean, and never on a blocked successor (its
  operator queues it when its predecessor closes). Where the repo reserves queueing to the operator
  (its CLAUDE.md says so), leave every slice unqueued and say so. A ticket that was **not** split is
  never queued by intake: queueing it is the operator's.

Then hand off: name the receipt's path, its lint result, each ticket text you amended, each
criterion with an `exempt` line and the row it cites, each doubt of the plan questions that you wrote
down, each question that the intake left under a `pause-and-ask` region, and the command that launches
the run. When such a question is about an `exempt` line, is one that a delegation does
not cover, or is a point of the plan questions that waits, say that the operator must settle it in the receipt before they launch, and how ("A
receipt that waits for an answer" above, and `interviewing-baseline`, "Test intent"). Under jira, when
the refusal of an outsider became a criterion, say that the edit must be in the ticket before the launch.
