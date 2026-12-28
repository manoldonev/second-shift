#!/usr/bin/env bash
# shellcheck disable=SC2016  # the $1 is for the script that printf writes
# The stand-in for the sandbox package: it takes the arguments the kit gives the package, runs the command with no isolation
# and logs the call to $FAKE_LOG.sandbox. $FAKE_SANDBOX: how the kit's own test of the sandbox goes wrong: dead does not
# start, leak-read reads the refused file, leak-host reaches the refused host.
set -uo pipefail
[ "$#" -eq 4 ] && [ "$1" = --settings ] && [ "$3" = -c ] || { echo "fake sandbox: unexpected arguments: $*" >&2; exit 64; }
jq -e '(.network.allowedDomains | length) > 0 and (.filesystem | has("denyRead") and has("allowRead") and has("allowWrite"))' "$2" > /dev/null || exit 65
printf '%s\n' "$4" >> "${FAKE_LOG:?FAKE_LOG is not set}.sandbox"
[ "${FAKE_SANDBOX:-}" != dead ] || { echo "fake sandbox: dead" >&2; exit 1; }
export SANDBOX_RUNTIME=1 TMPDIR="${CLAUDE_CODE_TMPDIR:?}"
if [[ "$4" == *probe.sh* ]]; then
  # the answers that the package gave to these two calls on macOS
  mkdir -p "$TMPDIR/probe-bin"
  [ "${FAKE_SANDBOX:-}" = leak-read ] || printf '#!/bin/sh\necho "cat: $1: Operation not permitted" >&2; exit 1\n' > "$TMPDIR/probe-bin/cat"
  if [ "${FAKE_SANDBOX:-}" = leak-host ]; then printf '#!/bin/sh\nprintf " code=200"\n'
  else printf '#!/bin/sh\necho "curl: (56) CONNECT tunnel failed, response 403" >&2; printf " code=000"; exit 56\n'; fi > "$TMPDIR/probe-bin/curl"
  chmod +x "$TMPDIR"/probe-bin/*; export PATH="$TMPDIR/probe-bin:$PATH"
fi
exec bash -c "$4"
