# review-replay eval — result rows

Append-only. `replay.py compare` writes one line per compare it completes, unless it runs with `--no-record`. `x/y`
is old/new. `set=` is `all`, or the tag the bars, E and the counts were read on. `runs=` is runs per case, `cases=` the
cases graded twice in both batches. `bar_e` and `bar_graded` are the lowest difference that is no loss, `bar_control`
and `bar_wrong` the highest. `detectable=` is the drop of E that the read catches about half the time, so `loss=no`
means only that no drop was caught. `removed=`, `dropped_lines=` and `decided_lines=` are per graded review. `cost=` is
the sum over both arms' runs, without the grader. A row names no case, repo, PR, ticket or path.

2026-12-25T12:01:36.390639+00:00 | arms=lane/lane | run_sh=aa6d41e16212bc95275f86b5b78a4cf8557e478d/5ed43c6c370a68b8bf705954962c484d059276d5 | set=all | runs=7/7 | cases=40 | e=92.45/92.38 | bar_e=-5.32 | bar_control=0.07 | bar_wrong=0.05 | bar_graded=0.00 | detectable=5.32 | loss=no | gain=untested | seat=untested | removed=0.00/0.00 | dropped_lines=0.00/0.00 | decided_lines=0.00/0.69 | cost=$1807.59 | cli=2.1.357 (Claude Code)/2.1.357 (Claude Code) | effort=high | models=claude-haiku-5-5+claude-opus-5-6/claude-haiku-5-5+claude-opus-5-6
