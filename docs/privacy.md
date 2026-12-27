# Privacy

second-shift is a set of Claude Code plugins that run on your machine, inside your own sessions. It has no servers, collects no telemetry, and sends nothing to its author. What a session reads goes to Claude. The list of plugins and hooks is in [`inventory.md`](inventory.md).

## What each feature reads and sends

- **Setup and runs.** They read and write your repository. Your tracker and code host are reached through your own `gh` login or your Atlassian MCP server. They get what the work needs: issues, labels, branches, pull requests, comments. The logs stay in `.claude/pipeline-state/`. Skills: [`onboard`](../plugins/second-shift/skills/onboard/SKILL.md), [`run`](../plugins/dev-pipeline/skills/run/SKILL.md).
- **Design work.** It reads the Figma frames that you point it at, through your Figma MCP server. The export of a Claude Design reads the screens that you pick through your claude.ai tools and writes them into your repo. Your Chrome, headless and with an empty profile, draws their pictures. Skill: [`design-faithful-spec`](../plugins/design-toolkit/skills/design-faithful-spec/SKILL.md).
- **Comparing frames with a page.** It reads the page in your own Chrome, with your logins, and the code of the sibling repos that you name. The pictures go to a scratch folder. It uploads them to GitHub only after you choose where, and an uploaded picture cannot be deleted. Skill: [`frame-compare`](../plugins/design-toolkit/skills/frame-compare/SKILL.md).
- **The Playwright Extension**, when you [set it up](live-render.md#your-own-chrome-for-an-interactive-comparison). It gives a connected client the cookies of the whole browser, not only of the tab that you pick. `frame-compare` does not read them. Page snapshots stay in `.playwright-mcp/` until you delete them.
- **Manual QA.** It reads single variables of your `.env` that you or `qa-context.md` name, and refuses a name that looks like a secret. It can load your app's credentials through the app's own config, and read its records and files. Those enter your session, with fields named like a secret redacted. It posts its result only after your yes. Skill: [`shakedown`](../plugins/review-toolkit/skills/shakedown/SKILL.md).
- **The sweep.** It opens the sessions of every project in one Claude directory (`CLAUDE_CONFIG_DIR`, else `~/.claude`), 7 days back by default, and the logs of the runs that they name. A script masks what it finds. The masked report, the candidates and up to 10 masked digests go to Claude. For a known problem, it asks GitHub for the state of an issue of second-shift, by number. All files stay in `second-shift/sweeps` in that directory. `key.json` there holds the real names. Skill: [`sweep`](../plugins/audit-toolkit/skills/sweep/SKILL.md).
- **Patterns.** After your yes, agents read up to 100 masked digests of the newest sweep, second-shift's public issues and your installed plugins. All of it goes to Claude. The files stay in the folder of that sweep. The agents may open only the files that they are given: an instruction holds them to that, not a guard. Skill: [`patterns`](../plugins/audit-toolkit/skills/patterns/SKILL.md).

second-shift has no credentials of its own. `gh`, git and the MCP servers use their own logins.

## Where the protection ends

- **Masking has limits.** A digest can still hold a name or a secret. The names of people are not masked. Neither is a name that stands only in free text, or a secret of an unknown shape that nothing announces.
- **The hooks guard against mistakes. They are no security boundary.** They do not stop a hostile pull request, prompt or model. The hooks of `shakedown` block a fixed list of commands that wipe data, and miss other ways to do it. They do not see what `npm run <name>` starts, or a wipe in your app's own code.
- **Some rules are only text.** No hook keeps `shakedown` inside your test organization, or checks who gets a message. Its test plan names both, so read them before you say yes.

## Retention

The author keeps nothing, because nothing reaches the author. Files in your repository and on your machine stay until you delete them, with two exceptions. A launch of a run removes the worktrees of finished PRs. When you turn on `scratch_cleanup_auto`, each session start deletes the folders in Claude Code's scratchpads that had no change for 7 days, or for the days that you set ([what stays](inventory.md#the-hooks)). What GitHub, Jira or Figma keep follows their own policies.

## Claude

What you and the plugins send to Claude is handled under Anthropic's terms and [privacy policy](https://www.anthropic.com/legal/privacy), as for any Claude Code session.

## Contact

Questions: [GitHub Issues](https://github.com/manoldonev/second-shift/issues). Security problems: [SECURITY.md](../SECURITY.md).
