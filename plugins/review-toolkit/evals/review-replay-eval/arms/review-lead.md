spawn: claude
allow: Read,Grep,Glob,Write,Edit,Skill,Agent,Workflow,Bash
---
Run the skill `review-toolkit:review-lead` with the Skill tool on pull request {pr} of this repository. The checkout you are in, `{checkout}`, is on its head. Its base branch is `{base_branch}`. Its ticket is issue #{issue}. Let the skill run as it is written.

Four facts about this session:

- The skill's `<scratch dir>` is `{scratch}`. Hold every file the skill puts in a scratch directory or a scratchpad there.
- Write files with the Write tool.
- No person answers: the session runs headless and nobody reads the chat.
- There is no Figma connector, no browser and no running app.
