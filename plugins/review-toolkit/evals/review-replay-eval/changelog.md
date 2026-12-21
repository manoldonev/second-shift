# review-replay eval — result rows

Append-only. `replay.py compare` writes one line per compare it completes, unless it runs with `--no-record`. `x/y`
is old/new. `set=` is `all`, or the tag the bars, E and the counts were read on. `runs=` is runs per case, `cases=` the
cases graded twice in both batches. `bar_e` and `bar_graded` are the lowest difference that is no loss, `bar_control`
and `bar_wrong` the highest. `detectable=` is the drop of E that the read catches about half the time, so `loss=no`
means only that no drop was caught. `removed=`, `dropped_lines=` and `decided_lines=` are per graded review. `cost=` is
the sum over both arms' runs, without the grader. A row names no case, repo, PR, ticket or path.

