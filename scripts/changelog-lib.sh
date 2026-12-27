#!/usr/bin/env bash
# changelog-lib.sh — the one reader of 'Changelog:' text. derive-release.sh and
# check-changelog-trailer.sh source it, so the check and the release page cannot disagree.
#
#   - A line that starts with 'Changelog:' opens a block, anywhere in the text: a squash body holds
#     the messages of all commits, and git reads trailers only in the last paragraph. Indented lines
#     continue the block.
#   - The lines of a block are joined with one space, then split at each 'Migration:' that follows a
#     space. The first part is the entry text, each other part is one migration.
#   - A migration is 'none' (any case, with or without one period), a row
#     ('if you <case> -> <action>', at most 200 characters) or another form.
#   - A 'BREAKING CHANGE:' footer ends at a blank line or at a line that starts another trailer. Only
#     a name with a capital and a hyphen counts as one, so a wrapped 'config-lint: ...' stays text.
#
# shellcheck shell=bash disable=SC2016  # jq programs in single quotes

CHANGELOG_JQ='
def strip: sub("^\\s+"; "") | sub("\\s+$"; "");
def is_none: strip | ascii_downcase | rtrimstr(".") | strip | . == "none";
def migration:
  "^[Ii]f you (?!-> )(?<case>\\S.*?) -> (?<action>\\S.*)$" as $row
  | strip
  | if is_none then {kind: "none", text: .}
    elif length <= 200 and test($row) then {kind: "row", text: .} + capture($row)
    else {kind: "other", text: .} end;
def read_changelog:
  reduce split("\n")[] as $line ({part: null, blocks: [], footer: [], outside: []};
    if $line | test("^Changelog:") then .part = "block" | .blocks += [[$line[10:]]]
    elif .part == "block" and ($line | test("^[ \\t]+[^ \\t]")) then .blocks[-1] += [$line]
    else
      if $line | test("^BREAKING CHANGE:") then .part = "footer" | .footer += [$line[16:]]
      elif .part == "footer" and ($line | test("\\S") and (test("^(Migration|[A-Z][A-Za-z]*(-[A-Za-z]+)+):") | not))
      then .footer += [$line]
      else .part = null end
      | if $line | test("^[ \\t]*Migration:")
        then .outside += [$line | sub("^[ \\t]*Migration:"; "") | strip | select(is_none | not)]
        else . end
    end)
  | def one_line: map(strip | select(. != "")) | join(" ");
    (.blocks | map(" " + one_line | split(" Migration:"))) as $blocks
  | {trailer: ($blocks | length > 0),
     entries: [$blocks[][0] | strip | select(. != "")],
     migrations: [$blocks[][1:][] | migration],
     footer: (.footer | one_line),
     outside: .outside};
'

read_changelog() { # stdin: a commit message -> stdout: one line of JSON
  jq -Rsc "$CHANGELOG_JQ read_changelog"
}
