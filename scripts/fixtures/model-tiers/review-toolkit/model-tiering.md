# review-toolkit (fixture)

This fixture carries the same parsed `## Tier alphabet` table the shipped doc does — the guard
reads the `Tier` and `Dispatch token` columns from the plugins folder it is given, so a fixture without one would make every case fail as
UNPARSEABLE-ALPHABET rather than exercising the check it is written for. Cases needing a custom
alphabet copy this tree and rewrite the table.

## Tier alphabet

| Tier      | Dispatch token | Rationale               |
| --------- | -------------- | ----------------------- |
| reasoning | opus           | Architectural reasoning |
| code      | sonnet         | Fast, capable code gen  |
| emit      | haiku          | Transcription-only sink |
