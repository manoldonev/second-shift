# Privacy

second-shift is a set of Claude Code plugins that run on your machine, inside your own Claude Code sessions. It has no servers, collects no telemetry, and sends nothing to its author.

## What it reads and writes

- **Your repository.** Onboard writes `.claude/second-shift.config.json`, `.claude/settings.json`, `.claude/second-shift.lock.json` and `.claude/SECOND-SHIFT.md`. A pipeline run writes its intake record under `docs/plans/` and its logs under `.claude/pipeline-state/`. You decide what to commit.
- **Your tracker and code host, through your own tools.** The plugins call GitHub through your `gh` login, to read issues, create labels, branches, pull requests and comments in your repo, and to read second-shift's public releases. Under JIRA they use the Atlassian MCP server you connected. Nothing goes to these services except what those actions need.
- **Figma or Claude Design, if you turn design support on.** The design plugin reads the frames or handoff you point it at. `/design-toolkit:frame-compare` also uses your own Chrome, with its logins, through one of two browser extensions. When you set up the `playwright-extension` server, it uses the Playwright Extension. Else it uses the browser you confirm through Claude in Chrome. In both, it runs page scripts to read computed styles, may click and type to reach a frame's state (it never submits, saves or sends), and moves the pointer and the keyboard focus to read hover and focus. To render each width, it resizes its own tab through the Playwright Extension. In Claude in Chrome it lays an iframe of the page over the page, or resizes the window when the page refuses that. It saves pictures of regions of that page through the same extension, and renders of the frames from the Figma MCP server, in the session scratchpad. It does not capture your screen. It reads no `.env` file. To tell a difference from your team's usual choice, it also reads the code of the sibling repos that your `qa-context.md` or you name, in your local checkouts. For each one it fetches the branch that `qa-context.md` names for that repo, else the default branch. After its report it asks where to post the crops of its findings: a public PR comment, a pending review that only you see until you submit it, or nowhere. It posts only after you choose, and only there, through your `gh` login. It first holds back a crop that shows a credential or a real person's data. Otherwise it posts nothing. `review-lead` and `/dev-pipeline:review` run the same comparison when the ticket or the PR links Figma frames. There frame-compare posts nothing itself. The review asks once, and only after your yes uploads the crops of its frame findings to GitHub and puts them in a pending review under your `gh` login. Only you see that review until you submit it. An uploaded crop cannot be deleted.
- **Your Chrome through the Playwright Extension.** This applies only when you add the `playwright-extension` server ([setup](live-render.md#your-own-chrome-for-an-interactive-comparison)). You approve each connection on a connect page in Chrome. When you put the extension's token in the server entry, that page is skipped. The session can reach the tabs you pick there and the tabs it opens. A connected client can also read the cookies of the whole browser. frame-compare does not read them. It works in a tab of its own and closes only that tab. The server writes page snapshots, which hold page text, and pictures to its output directory, by default `.playwright-mcp/` in your repo, which git ignores. frame-compare moves its crops from there to the session scratchpad. The snapshots and every other file stay there until you delete them.
- **The saved screens of a Claude Design.** Intake saves the screens that you pick in `.claude/pipeline-state/<issue>-design/`, on the machine where it runs. They are never committed: the committed record holds only the design's link, its version, and the path and hash of each file. A run copies the files into its scratch dir for each build and each review. At the end it archives that dir, with the last copy in it, into its state dir under `.claude/pipeline-state/` on the same machine.
- **The lane review's headless browser.** On a ticket with design frames and servers that the run starts, an unattended `/dev-pipeline:run` review starts a pinned headless Playwright MCP browser, `@playwright/mcp`, which `npx` fetches from the npm registry. It drives your installed Google Chrome in an isolated temporary profile, with none of your logins. With `design.liveRender.storageState` set, that browser loads the stored login in that file, its cookies and its local storage, at the start of each review. The review uses it on the servers that the run started. Its screenshots and snapshots go to the run's scratch dir. At the end the run archives that dir into its state dir under `.claude/pipeline-state/`, and removes it.

second-shift reads no credentials of its own. `gh`, git and MCP servers use their own logins. When doctor prints your config for a bug report, it masks the value of every key named like a secret.

`/review-toolkit:shakedown` itself reads only the `.env` variables that your `.claude/second-shift/qa-context.md` names, one at a time, from your backend checkout; it refuses a name shaped like a secret or a URL value with credentials in it, and never reads or prints the whole file. It can also boot your app from a script. Then your app's own config loads its credentials, and the skill can read stored records through the app's database connection. When the test involves a second app, a script can load that app's credentials through that app's own config, without a boot. The script then reads that app's database and stored files, and changes nothing there. Those records and files enter your Claude session, with the fields named like a secret redacted. Its hard rules are instructions to the model: it starts no listening server except a throwaway database, in memory or in a Docker container, and your app on it, on loopback only, stops no server of yours, writes nothing directly to the app's database, and prints no credential.

Hooks enforce two parts of these rules. They guard against an honest mistake, yours or the model's, not against a hostile pull request, prompt or model. They start with the skill, and stay on until you answer yes to `Is the test run over?`, a run whose test plan never got your yes ends by itself, the session ends, or you type `/clear`.

- **Your yes comes first.** Before you answer yes to the test plan, the hooks block a call that starts the app, runs a script or sends a change with `curl`. One script is free: the read-back script that your `qa-context.md` declares. The hooks do not check that it only reads. They do not stop other changes, such as a click in the browser or `git push`. Your own Claude Code permissions decide about those.
- **A fixed list of wipes.** With or without your yes, the hooks block these forms. They look in a command, in the script file that it names and in a script sent to the browser. Harmless text that holds a form is blocked too, except in a plain read. A `*.spec.*` or `*.test.*` file is not searched, unless it is in the scratch folder.
  - SQL: `DROP TABLE`, `DROP DATABASE`, `DROP SCHEMA`, `TRUNCATE TABLE`, and `DELETE FROM` or `UPDATE … SET` with no `WHERE`.
  - Calls: `dropDatabase(`, `dropCollection(`, `.drop()`, `.truncate(`, `deleteMany()`, and `delete`, `deleteMany`, `remove`, `update` or `updateMany` with `{}` as the first argument.
  - Commands: `dropdb`, `docker compose down -v`, and `npm`, `npx`, `yarn`, `pnpm`, `make`, `rake`, `prisma`, `knex` or `sequelize` with the word `migrate`, `seed` or `reset`.
  - Test code: an import from a folder named `test`, `tests`, `__tests__`, `fixtures`, `seeds` or `jest-setup`.
- **One exception, for a throwaway container.** After your yes, one fixed `docker exec` command may apply a SQL file with such a form, for example a migration of your repo, to the database container that the same session started. The container is named `shakedown-throwaway-<session id>`, and Docker downloads its image when it is not on your machine. The hooks block another way to start a container of that name, such as with a volume or an env file. They also block the fixed command for a SQL file that can reach another server, such as one with `\connect`, `dblink` or `CREATE SERVER`. They keep an empty marker file for the container in your temp folder until you answer yes to `Is the test run over?`.

The hooks also ask you before the edit tool changes a file outside the session's scratch folder, before `deleteMany` or `updateMany` with any filter, before `git checkout --`, `git checkout .`, `git restore`, `git reset --hard` and `git clean -f`, and before a subagent starts.

After your yes to a test plan that shows the exact patch, the skill can change tracked files, files in `node_modules` and one setting in `.env` of a checkout under test, and undoes the edit at the end. It uses a command for this, so the hooks do not ask about these edits.

The hooks do not catch another way to wipe data. They also do not catch:

- what `npm run <name>` or `make <target>` runs
- a wipe inside your app's own code, or in a file that a script loads
- a script whose path holds a variable, or a script that the same command writes
- a script that the command names only by its package or module, such as `go run .` or `python -m <name>`, or that `package.json` names for `node .`
- a wipe through a tool that is not a command or a browser, such as a database MCP server
- a file that a command changes, instead of the edit tool, after your yes
- anything after a `/resume`, until the skill starts again
- a change that an old yes allows, until the skill asks `Start?` again. This can happen after a `/resume` to another session and back in the same Claude Code process. In Claude Code before 2.1.214, it can happen after any resume.

No hook keeps a run inside your test organization, and no hook checks who gets a message. Only the skill's text holds these two rules. The test plan names the organization and each address, so check them before you say yes.

A hook that fails or runs out of time blocks the action. Claude Code before 2.1.295 ignores the setting for this, so there a hook that runs out of time lets the action through.

## Retention

The author keeps nothing, because nothing reaches the author. Files in your repository and on your machine stay until you delete them. What GitHub, JIRA or Figma keep follows their own policies.

## Claude

What you and the plugins send to Claude is handled under Anthropic's terms and [privacy policy](https://www.anthropic.com/legal/privacy), as for any Claude Code session.

## Contact

Questions: [GitHub Issues](https://github.com/manoldonev/second-shift/issues). Security problems: [SECURITY.md](../SECURITY.md).
