#!/usr/bin/env bash
# shellcheck disable=SC2016  # the $1 is for the script that printf writes
# The stand-in for the sandbox package: it takes the arguments the kit gives the package, runs the command with no isolation
# and logs the call to $FAKE_LOG.sandbox. $FAKE_SANDBOX: how the kit's own test of the sandbox goes wrong: dead does not
# start, leak-read reads the refused file, leak-list lists the refused folders, leak-host reaches the refused host.
# $FAKE_SANDBOX_AT: a part of the folder of the only run where it goes wrong. $FAKE_SANDBOX_LATE: the same of a run whose test
# waits until the kit is done with the test of another run.
set -uo pipefail
[ "$#" -eq 4 ] && [ "$1" = --settings ] && [ "$3" = -c ] || { echo "fake sandbox: unexpected arguments: $*" >&2; exit 64; }
jq -e '(.network.allowedDomains | length) > 0 and (.filesystem | has("denyRead") and has("allowRead") and has("allowWrite"))' "$2" > /dev/null || exit 65
printf '%s\n' "$4" >> "${FAKE_LOG:?FAKE_LOG is not set}.sandbox"
[[ "$2" == *"${FAKE_SANDBOX_AT:-}"* ]] || FAKE_SANDBOX=""
[ "${FAKE_SANDBOX:-}" != dead ] || { echo "fake sandbox: dead" >&2; exit 1; }
export SANDBOX_RUNTIME=1 TMPDIR="${CLAUDE_CODE_TMPDIR:?}"
if [[ "$4" == *probe.sh* ]]; then
  if [ -n "${FAKE_SANDBOX_LATE:-}" ] && [[ "$2" == *"$FAKE_SANDBOX_LATE"* ]]; then
    for ((i = 0; i < 300; i++)); do ! grep -qs "^host" "${2%/runs/*}"/runs/*/sandbox/probe.log || break; sleep 0.1; done
    sleep 3
  fi
  # the answers that the package gave to cat and curl on macOS
  mkdir -p "$TMPDIR/probe-bin"
  [ "${FAKE_SANDBOX:-}" = leak-read ] || printf '#!/bin/sh\necho "cat: $1: Operation not permitted" >&2; exit 1\n' > "$TMPDIR/probe-bin/cat"
  # as on Linux, where a refused folder lists as empty, or as the way to an allowed place in it: here the run's own folder
  [ "${FAKE_SANDBOX:-}" = leak-list ] || printf '#!/bin/sh\n[ ! -d "$2/runs" ] || echo runs\n' > "$TMPDIR/probe-bin/ls"
  if [ "${FAKE_SANDBOX:-}" = leak-host ]; then printf '#!/bin/sh\nprintf " code=200"\n'
  else printf '#!/bin/sh\necho "curl: (56) CONNECT tunnel failed, response 403" >&2; printf " code=000"; exit 56\n'; fi > "$TMPDIR/probe-bin/curl"
  chmod +x "$TMPDIR"/probe-bin/*; export PATH="$TMPDIR/probe-bin:$PATH"
fi
exec bash -c "$4"
