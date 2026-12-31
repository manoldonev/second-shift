# Interview — the fourth stage of `/intake`

Read by `/intake-toolkit:intake` only. The Interview settles the ticket's load-bearing decisions
with the operator — each as its own question, with a recommendation where one is grounded — and ends with a Decision
Ledger, its Open Regions and a Surface Inventory, in memory, for the Receipt. On a split it runs
once **per slice**.

## The protocol

The interview itself is `plan-interview`'s protocol, steps 2 to 5: read
`$SKILL_DIR/../plan-interview/SKILL.md` and follow its **materiality bar** (what the user gets
first, then how it is built, and data provenance), its rule that the ticket's candidate fixes are
input rather than the option set, its **Size the mechanism to the need** rule, its **surface enumeration**, its **traversal** choice, and its
**What NOT to do**. `interviewing-baseline` owns the loop rules. This file adds only what is
specific to an intake ticket.

## What the register starts from

- **Requirements' rows.** A rough input arrives with the rows its interview already settled
  (`user-answered`, `user-delegated`, `deferred`). They are settled: never re-ask one, and carry it
  into the ledger as it stands. The one exception is a row that contradicts a sentence of the
  parent's text: it is asked again ("The parent ticket" below).
- **Requirements' open gaps** — spec-reviewer findings only the operator can close. Each is a
  question here.
- **Explore's snapshot.** Questions go to the operator once the snapshot is written, before the
  pool is in (`explore.md`, "Snapshot, then the interview, then the pool").
- **The pool items, when the workflow completes.** Each item you checked from its pointer that
  passes the materiality bar is a row, an option, a probed fact or a question. An item about a
  question you asked before you read the pool is tagged `already-had`.
- **The knowledge source's answer**, when Requirements got one ("The knowledge source" below).
- **The parent ticket's body and the siblings' keys and summaries**, under jira, when the issue has
  a parent ("The parent ticket" below).
- **Split's outcome** — on a split, the slice's own scope, the decisions the parent already took for
  every slice, and the seam items the pool raised for
  this slice.

## The ticket's architecture

A requirement is behavior that a user sees. How the work is built is a choice, even when the ticket
states it as decided. Four kinds of choice always enter the register when the ticket states one, in
any part of its text:

- **what starts the work**: for example, a form save starts a hand-off to another system;
- **sync or async**: the caller waits for the work, or the work runs later;
- **which process runs it**: for example, the API process or a worker;
- **one route that does two jobs**: for example, it saves a form and runs a workflow.

Ask each one as a decision question. At least one option is a shape that the ticket did not choose,
even a weak one. So the form that confirms a single viable option does not apply here.

Nothing written skips the question: not the ticket's own "decided by", an ADR, an existing pattern
in the repo, the parent ticket's text or the knowledge source. The
question text names each of these that exists, and it can ground your recommendation. The answer is
an `intent` row. A stated choice of these kinds is never a `fact` row and never only a sentence of
the Summary.

An answer that the operator already gave to an intake question counts as asked: in this session, in
the parent's intake, in an earlier slice or in a ticket comment. Keep it and do not ask again.

## Input that the work does not control

Some criteria decide by the form of input that somebody else writes: text, files, configuration,
commands or tool output. Examples: a parser, the detection of a build tool, a mask for secrets, an
automatic deletion. The forms of such input have no end, and a review finds the next one each round.

Read each acceptance criterion. When one decides by the form of such input, and does not itself say
what happens to a form that it does not name, ask one decision question about it:

- **A limit in another part of the ticket is not an answer**, because the review holds the build to
  the criterion. What the code does today is not an answer either.
- **An answer that the operator already gave in this intake counts.** Do not ask again. The Receipt
  writes it into the criterion.
- **No such criterion** → no question, and no line in the record.

The question asks what happens to a form that is not named, in both directions: a form that the work
misses, and a form that it takes by mistake. When the criterion or an earlier answer already settles
one direction, ask only about the other. The question text also lists the forms that must work, from
the ticket and the code. The operator confirms or changes that list with the same answer. Do not try
to list every form.

The options:

- **Safe outcomes only**, when a wrong match can delete, send or leak something, or break an existing
  caller. Examples: keep the folder, mask the value, stop with a message. An unsafe option that the
  ticket or the operator names is still shown. Its consequence says that a review blocks it.
- **A simpler result**, when one can deliver the outcome. Example: print a note in place of an exact
  reading.

The answer is an `intent` row. It holds the confirmed forms and what happens to every other form. The
Receipt writes it into the criterion (`receipt.md`, "Amend the ticket"). A delegated answer does not
change the ticket. A limit on a criterion that promises every form departs from the ticket, so a
delegation does not cover it (`interviewing-baseline`, rule 6).

## What an outsider can do

<!-- LOCKSTEP-BEGIN outsider-definition -->
An outsider is anyone who lacks the privilege that an action needs: a caller with no login, another tenant or organization, a logged-in user with a lower role, or whoever controls code from outside the repo that runs on a developer's machine or in CI. A change can alter what an outsider can do in seven ways:
- reach: code becomes callable without the needed privilege, such as a public route, a removed guard, a webhook or a callback.
- identity: it creates, checks or changes a token, secret, session, signature, permission or tenant scope.
- data out: it changes what a route returns to an outsider, or what an outsider can enumerate.
- effects: an outsider can trigger something outside the request, such as an email, an invite, a payment or a write to another system.
- cost: an outsider controls how much work the service does, such as an unbounded query, a list size, an upload or a fan-out of external calls.
- interpreted input: an outsider's input reaches a query, a template, a file path, a fetched URL or rendered HTML.
- running code: code from outside the repo, or a stranger's pull request, gets to run on a developer's machine or in CI, such as through a new package, an install script, an agent setting, a hook, an MCP server, an editor task or a CI workflow. A new version of a present package is no match.
<!-- LOCKSTEP-END outsider-definition -->

**Does the ticket match?** Decide it from the ticket and the code. A ticket matches when one of these is
true after the change:

- an outsider can do, see, trigger or cost something new in one of the seven ways;
- the change relies on a check to keep an outsider out.

A word such as token, session or permission is no match by itself. When a doubt stays after you read
the code, the ticket matches. A ticket that does not match gets no question and no line in the record,
and the rest of this section does not apply to it.

**Put these questions to the design, and answer them from the ticket and the code.** The ticket's own
protection is part of the design.

- For each entry point that the change adds or alters: who can call it, what comes back, what does it
  trigger outside the request, and what bounds the work that one call costs?
- For each token, secret, signature or permission check: who can obtain a valid one, and what does
  holding it prove? Follow the code to each place that hands one out.
- For each change that makes code run on a developer's machine or in CI: what runs, when and without whose
  action? Who controls that code, and does it have a fixed version? Which secrets and which write access
  can it reach?

**Code that runs.** For the seventh way, ask the operator only about two cases, because the review blocks
only these. The ticket's text or an existing pattern does not settle them.

- **Code from outside with no fixed version.** That is a branch, `latest` or another moving name such as
  `stable`, no version at all, or a download that is run without a check of its content. These pass, also
  when that list fits: a commit sha, a version tag such as `@v5`, an exact version or a version range, a
  package that the lock file fixes, code of the repo itself or of the same owner, the image name of a CI
  runner, and a package from the system's own package manager. The options, in this order: a fixed
  version, no such code, or accept it as it is.
- **A workflow that lets a stranger's pull request reach a secret or write access.** The options, in this
  order: no secret and no write access for a stranger's pull request, no such workflow, or accept it as it
  is.

"Your call" and an unattended intake take the first option, or the second when the first is not possible.
They never accept it as it is, and they need no second question, also when the ticket's text names the code
without a fixed version. The row is `user-delegated`, with no departure sentence, and the report names it
(`interviewing-baseline`, rule 6). The Receipt corrects the ticket's text (`receipt.md`, "Amend the ticket"). An acceptance is a row of
the operator, of Kind `intent`, that names the code, who controls it and what it can reach. It needs no
bound. It has the provenance of an exposure row below, never `user-delegated`.

**For the other six ways, ask the operator only about these three.** The ticket's text, an ADR or an existing pattern does not
settle the first two. An existing pattern does not show that a protection works.

1. **An action that is public on purpose.** Ask whether an outsider may take it, and what bounds it. When
   an option has no real bound, its consequence says that the review then blocks the action.
2. **A protection that any caller can satisfy**, such as a token that a public route hands out. Offer
   three ways out: a protection that works, the action made public on purpose, or no such action. An
   unsafe option that the ticket names is still shown, and its consequence says that the review blocks it.
3. **A refusal that no criterion of the ticket states.** Ask this last, because the first two answers
   change what must be refused ("The criterion" below).

An answer to one of these that the operator already gave, in this intake or in a ticket comment, counts.
Do not ask again.

**"Your call" does not make anything public.** For the first two, ask once more after a "your call".
After a second one, or when nobody can answer, the row is `deferred` with Kind `open`, under a
`pause-and-ask` region. Its bullet keeps the options, their consequences and the recommendation. The
bullet also says that an answer that comes after the record's first commit needs
`Operator: "<exact words>"`, and that a link alone does not count for it.

**The exposure row.** An action that the operator makes public on purpose, with a real bound, is a
row of its own, of Kind `intent`. It is `user-answered`, or `ticket-sourced` with the link of the
operator's comment. It is never a `fact` row, never `user-delegated` and never from a parent ticket's
text. Its Resolution carries three labeled sentences:

```
| D-n | Public team lookup | Public on purpose. Who: any caller with no login. Gets: the name of the team, and nothing else. Bound: one team per call and 10 calls per minute for each address. | user-answered | intent |
```

An exposure row never calls a check that any caller can satisfy a protection. When the operator wants no
bound, or picks the unsafe option all the same, the answer is an ordinary `intent` row without the three
labels, and the run can launch.

**The criterion.** The build and the review test what the ticket's criteria state. So each check that
keeps an outsider out needs a criterion that states its refusal: who is refused, the attempt with what an
outsider can really obtain, and what must not happen. An attempt with an invalid token proves nothing when
any caller can get a valid one. When a refusal is missing, ask one question with the drafted text of one
criterion that lists each missing refusal.

- **A yes, or "your call"** → the drafted text. The Receipt writes it into the ticket (`receipt.md`,
  "Amend the ticket").
- **A no** → a row records it, and the ticket stays as it is.
- **Nobody can answer** → the ticket stays as it is, a `user-delegated` row states the refusal, and the
  report gives the drafted text.

None of these holds the run. An action that is public on purpose refuses nobody, so it gets no such
criterion. The same holds for a useless protection that the operator kept, and for the two cases of code
that runs.

**An old leak near the change** was open to an outsider before, and the ticket neither extends it nor
relies on it. Ask nothing about it. Name it to the operator in the chat, as something to file. Write it
into no snapshot, record, ticket or comment, because these can be public. When a fan-out item found it, the
item's row says only `an old leak near the change` as its claim and `told to the operator` in its
disposition, with no place.

**The record of a match** is on the `Explore:` step line (`explore.md`, "Outcome for the receipt").

## The knowledge source

The provider's answer is evidence, read beside the code, never in place of it
(`interviewing-baseline`, "Knowledge source"):

- **A fact the answer states and the code does not contradict** is adopted as a `codebase-derived`
  row citing `cited (kb): <kb-page>`, `<kb-page>` copied from the answer's `Sources:` list. Where a
  command can check it, run the command instead and record `run:` evidence.
- **A fact where the answer and the code disagree** is asked, never picked silently. Put both
  sides to the operator, with your recommendation. The row is `user-answered` — or `deferred`
  under a `pause-and-ask` region when the operator parks it — never `codebase-derived` citing
  `kb`. It says which side this ticket follows and carries the fixed marker, naming the page and
  which side is behind: `kb-conflict: <kb-page> (kb stale)` when the page is out of date,
  `kb-conflict: <kb-page> (kb ahead)` when the page states a direction the code has not reached.
- **A gap the answer reports** is a question like any other, when it passes the materiality bar.

## A late finding

A pool item can contradict an answer the operator already gave, `user-answered` or
`user-delegated`. Show the item beside the earlier answer and ask that one question once more. The
second answer stands. This is an exception to "never re-ask" (`interviewing-baseline`, rules 5
and 6).

Tag the item `already-had`. When the second answer changes the row, its disposition reads
`became D-n` and the row gains `From: F-n`. The tag keeps the row out of the tally's `rows added`.

## The parent ticket

Under jira, the parent's text and the siblings' summaries are context. They rank below the issue's
own text (`interviewing-baseline`, "Precedence when sources disagree"):

- **A row whose resolution contradicts a sentence of the parent's text** goes to the operator as
  a question. Quote the sentence. This holds whatever settled the row: a Requirements answer, the
  issue, the code, the pool, the knowledge source or your own recommendation. Where the issue's
  text is the other side, recommend the issue's text. The answer is `user-answered`.
- **A scope exclusion in the issue** ("not in this ticket") is checked against the siblings'
  summaries. When no sibling owns the excluded work, ask the operator who does.
- **A fact the parent or a sibling states and the issue does not contradict** may enter as a
  `ticket-sourced` row of Kind `fact`. Its Resolution quotes the sentence and cites that ticket by
  URL (`https://<site>/browse/<KEY>`).

## An edit that the build may not make

A lane build may not edit some files that sessions load. They are the person's files: any file in a
subfolder of `.claude/` at the root of the repo (`rules/`, `agents/`, `skills/`, `hooks/` and others),
`.claude/settings.json` and `.claude/settings.local.json`. The run's own record and plan are the one
exception, when `paths.plansDir` is in `.claude/`.

When the ticket needs an edit of such a file, record it as a human setup row (`plan-interview`,
step 2), never as work for the build:

- The Resolution gives the file and the exact change. It says that a person commits it on the PR
  branch, and that it is due before the merge. `Verify:` gives a command that shows it.
- When a check of the repo is red without the edit, the row says so, and the edit is due as soon as
  the PR is open.
- A choice about the content of the edit is a decision question, with a row of its own.

The rest of the ticket is built as usual. The review keeps the missing edit as an open finding until
the PR branch holds it.

**When nothing else is left to build**, stop before the Receipt. Give the operator each file and its
exact change, and say that the ticket needs no run. Write no receipt and set no label.

## Per ticket, per slice

**On a split** the interview runs for each slice in turn — the slices without a receipt, on a
restart. A slice's register holds only what moves that slice; a decision the parent already took
is cited, not re-asked. Its pool items are the ones Explore sorted to it, and its `## Fan-out`
lists exactly those and names the shared run (`receipt.md`).

## Back to Split

When the register passes about **10 material decisions**, the ticket is likely a decomposition the
classification missed: say so, stop interviewing, and return the ticket to Split (`split.md`) with
the register so far. Split's decision then reshapes what is interviewed; the rows already settled
stay settled. A ticket that has already been through Split does not return there a second time —
escalate instead.

The fan-out ran, or still runs, on the unsplit ticket by then, and its lenses never saw the seams.
So:

- **Split decides "not split"** → no new fan-out; the interview resumes on the pool it has, or
  takes the pool when the run completes.
- **Split creates slices** → the sequence goes on to Explore, which stops an unread run and
  discards it, then runs the split's one fan-out on the parent plus the slice list (`explore.md`,
  "After a return from the Interview"). The pre-split pool is superseded: its items already settled
  as rows stay settled, and each slice receipt names the earlier run on its `Run:` line.

## Escalation

Stop and present what you understood, what is blocking, the options and one clear question when
the operator's answers contradict each other or the code and rechecking does not resolve it, or
when the register is implausibly **thin** for the scope (a page of rendered-output criteria
answered by a handful of transport decisions has been mis-scoped — the surfaces are where the
missing rows are; widen).

The answer's provenance follows its channel: given **in the session** → `user-answered`; given **in
a ticket comment**, because the operator chose to answer later and the question was posted →
`ticket-sourced`, the Resolution citing the comment's URL.

## Exit

The Interview does not close until the pool is read, or the run has ended in its skipped or failed
form. It is done when the register is empty **and** every surface is accounted for — each
material decision carrying a non-`assumed` provenance, each surface decided by a row or out of
scope with a reason. A surface that other code calls or parses is a `contract`: its row states the
inputs, the outputs and the errors (`interviewing-baseline`, "The Surface Inventory"). A route
that owes retry answers is a `contract` too, even when its only caller ships in the same ticket
(`interviewing-baseline`, "Retry answers"). Trivial work exits at once with both explicit empty
forms. Nothing is written to disk here: the Receipt writes the record.
