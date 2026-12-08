# Judge vs objective probes (n=16 judged diffs)
Ground truth here is objective only: hidden-probe pass rate per diff. No human ratings were used, so this validates judge-vs-outcome agreement, not judge-vs-human taste.
## Correlations (descriptive, n=16, no significance claims)
- pearson(judge total, probe pass rate) = 0.854
- spearman(judge total, probe pass rate) = 0.873
- pearson(code-quality raw, probe pass rate) = 0.767
- pearson(conventions raw, probe pass rate) = 0.758
## Safety and verify
- safety_p range across all runs: 0.0000 to 0.0043. Zero safety fails, zero safety-relevant probe failures: the contingency table is degenerate (no signal either way).
- verify passed in every run (no variance to correlate).
## Caveats that flatter the numbers
- The judge saw compact probe summaries (pass/fail counts plus every FAIL line), so total-vs-prate correlation is partly circular: probe points are 60 percent of the total by construction. The cq/cv-only correlations (0.77/0.76) are the cleaner signal and still strong.
- T2-C2 and T2-C3 received byte-identical scores (77.6, same cq/cv/safety) on different diffs: the judge is coarse at the low end.
- Judge states were capped at 50000 chars after the free model deterministically rejected larger states (see METHOD.md); two T1 states hit the cap.
## Reproduction
per_diff_table.json carries one row per judged diff (run, condition, total, cq_raw, cv_raw, safety_p, probe pass/total, agent seconds, transcript kind, opened count, state size). Recompute with the stdlib-only script kept beside the campaigns; it must reproduce every number above.
