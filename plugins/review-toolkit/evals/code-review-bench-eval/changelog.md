# code-review-bench eval — run log

Append-only. One line per arm per run, written by `bench.py`. The `model=` field is the id the CLI
resolved for the reviewer and the key two rows are compared on; `judge=` is the resolved judge id,
`calib=` the judge's agreement with the published verdicts on that set, and `set=`/`prs=`/`runs=`
say what was measured. Compare rows only within one `set`. Older rows were produced before the
harness existed; their `note` says how. The six rows dated 2026-10-21 and 2026-10-22 credited one
comment against every known bug it matched; rows after them credit each comment to at most one,
its most confident match, so their `tp`, `prec`, `recall` and `hc` can differ on the same reviews.

2026-10-21T13:00:00+00:00 | agent=review-lead-standalone | sha=46ca2f44 | model=claude-fable-5-1 | judge=claude-opus-5-5 | set=dev | prs=10 | runs=1 | prec=0.34 | recall=0.62 | f1=0.44 | hc=25/36 | tp=34.0 | fp=65.0 | fn=21.0 | calib=95% | voided=0 | turns=51/36.6 | wall=780s | cost=$0.00 | note="pre-harness manual run; judge batched per arm (one Opus agent), calibration 52/55 on one published tool; specialist seats on their own tiers"
2026-10-21T13:00:00+00:00 | agent=tob-differential-review | sha=46ca2f44 | model=claude-fable-5-1 | judge=claude-opus-5-5 | set=dev | prs=10 | runs=1 | prec=0.44 | recall=0.75 | f1=0.55 | hc=31/36 | tp=41.0 | fp=52.0 | fn=14.0 | calib=95% | voided=0 | turns=0/0.0 | wall=0s | cost=$0.00 | note="pre-harness manual run; skill files read from upstream commit 123037ec by an agent, not the installed plugin; judge batched per arm"
2026-10-21T13:00:00+00:00 | agent=correctness-prototype | sha=46ca2f44 | model=claude-fable-5-1 | judge=claude-opus-5-5 | set=dev | prs=10 | runs=1 | prec=0.55 | recall=0.49 | f1=0.52 | hc=26/36 | tp=27.0 | fp=22.0 | fn=28.0 | calib=95% | voided=0 | turns=0/0.0 | wall=0s | cost=$0.00 | note="pre-harness manual run; a caller-trace-only prompt that is not an arm here; judge batched per arm"
2026-10-21T13:00:00+00:00 | agent=plain | sha=46ca2f44 | model=claude-fable-5-1 | judge=claude-opus-5-5 | set=dev | prs=10 | runs=1 | prec=0.44 | recall=0.67 | f1=0.53 | hc=29/36 | tp=37.0 | fp=47.0 | fn=18.0 | calib=95% | voided=0 | turns=0/0.0 | wall=0s | cost=$0.00 | note="pre-harness manual run; judge batched per arm"
2026-10-22T22:26:35.713401+00:00 | agent=plain | sha=666d16c | src=installed | model=claude-opus-5-5 | judge=claude-sonnet-5-5 | set=dev | prs=10 | runs=2 | prec=0.50 | recall=0.65 | f1=0.56 | hc=28/36 | tp=35.5 | fp=35.5 | fn=19.5 | calib=93% | voided=0 | turns=33/11.4 | wall=189s | cost=$14.87 | note="PM-1 for the one-session lane review: lane-review vs plain, Opus reviewer"
2026-10-22T22:26:35.713401+00:00 | agent=lane-review | sha=666d16c | src=installed | model=claude-opus-5-5 | judge=claude-sonnet-5-5 | set=dev | prs=10 | runs=2 | prec=0.51 | recall=0.59 | f1=0.55 | hc=28/36 | tp=32.5 | fp=31.0 | fn=22.5 | calib=93% | voided=0 | turns=44/14.8 | wall=258s | cost=$17.81 | note="PM-1 for the one-session lane review: lane-review vs plain, Opus reviewer"
