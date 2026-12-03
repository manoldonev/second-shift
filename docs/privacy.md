# Privacy

second-shift is a set of Claude Code plugins that run on your machine, inside your own Claude Code sessions. It has no servers, collects no telemetry, and sends nothing to its author.

## What it reads and writes

- **Your repository.** Onboard writes `.claude/second-shift.config.json`, `.claude/settings.json`, `.claude/second-shift.lock.json` and `.claude/SECOND-SHIFT.md`. A pipeline run writes its intake record under `docs/plans/` and its logs under `.claude/pipeline-state/`. You decide what to commit.
- **Your tracker and code host, through your own tools.** The plugins call GitHub through your `gh` login, to read issues, create labels, branches, pull requests and comments in your repo, and to read second-shift's public releases. Under JIRA they use the Atlassian MCP server you connected. Nothing goes to these services except what those actions need.
- **Figma or Claude Design, if you turn design support on.** The design plugin reads the frames or handoff you point it at.
- **The audit log.** audit-toolkit records the agent's tool calls in `.claude/audit/` on your machine. It stays there.

second-shift reads no credentials of its own. `gh`, git and MCP servers use their own logins. When doctor prints your config for a bug report, it masks the value of every key named like a secret.

`/review-toolkit:shakedown` itself reads only the `.env` variables that your `.claude/second-shift/qa-context.md` names, one at a time, from your backend checkout; it refuses a name shaped like a secret or a URL value with credentials in it, and never reads or prints the whole file. It can also boot your app from a script. Then your app's own config loads its credentials, and the skill can read stored records through the app's database connection. Those records enter your Claude session, with the fields named like a secret redacted. Its hard rules are instructions to the model: it starts no listening server except a throwaway database and your app on it, on loopback only, stops no server of yours, writes nothing directly to the app's database, and prints no credential.

Hooks enforce two parts of these rules. They start with the skill, and stay on until the session ends or you type `/clear`.

- **Your yes comes first.** Until you answer yes to the test plan, the hooks block each call that starts the app, runs a script or sends a change. Reading stays free. The hooks ask you about a command that they do not know. After you answer stop, they ask you about a PR comment, so you can still request one.
- **No wipe.** With or without your yes, the hooks block a command, a script file or a browser script that wipes data or changes many rows, and a script that loads your repo's test code. They check each line of a shell script like a typed command. They ask you about a target of `make` or another task runner, because they do not read what it runs. They also ask about a delete by an id that can match more than one row.

The hooks also ask you before an edit outside the session's scratch folder and before another skill loads, and they block subagents.

The hooks compare text with known patterns. They also block a call to your app's own bulk feature when its name looks like a wipe, such as `deleteMany`. The report then lists that check as not run.

They do not catch:

- a wipe that no pattern covers, such as one through a less common library or database tool
- a wipe inside your app's own code, or in a file that a script loads
- a wipe in a script that the same command writes and runs
- a wipe or a test run that a script in another language starts as a command, unless the script's text matches a pattern
- a wipe in text that another program produces for the command, such as a download or a decoded file
- a file that a command changes, instead of the edit tool, after your yes
- anything after a `/resume`, until the skill starts again

A hook that fails or runs out of time blocks the action. Claude Code before 2.1.295 ignores the setting for this, so there a hook that runs out of time lets the action through.

## Retention

The author keeps nothing, because nothing reaches the author. Files in your repository and on your machine stay until you delete them. What GitHub, JIRA or Figma keep follows their own policies.

## Claude

What you and the plugins send to Claude is handled under Anthropic's terms and [privacy policy](https://www.anthropic.com/legal/privacy), as for any Claude Code session.

## Contact

Questions: [GitHub Issues](https://github.com/manoldonev/second-shift/issues). Security problems: [SECURITY.md](../SECURITY.md).
