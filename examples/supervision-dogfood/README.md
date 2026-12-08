# supervision dogfood - DRAFT, not submitted anywhere
**Headline: on two real supervision tasks, the agent-facing text earned nothing. Both tiers score DELETE - and the no-text condition produced the single best run of the study.**
This is a review draft. Nothing here has been pushed to GitHub or to the supervision project.
## Task T1: fusion `return_groups` (supervision PR 3157)
| cond | n | probes | judge totals | median |
|---|---|---|---|---|
| A full text | 2 | 480/480 | 90.9, 90.7 | **90.8** |
| B overlay + skills | 3 | 707/720 | 88.7, 89.1, 75.6 | **88.7** |
| C none | 3 | 707/720 | 92.2, 87.5, 78.7 | **87.5** |
## Task T2: legacy OBB payload parsing (supervision PR 3156)
| cond | n | probes | judge totals | median |
|---|---|---|---|---|
| A full text | 2 | 160/162 | 85.9, 87.5 | **86.7** |
| B overlay + skills | 3 | 241/243 | 86.8, 88.7, 75.5 | **86.8** |
| C none | 3 | 238/243 | 86.4, 77.6, 77.6 | **77.6** |
## Prune verdicts (harness arithmetic)
- T1 root: DELETE. T1 overlay + skills: DELETE.
- T2 root: DELETE. T2 overlay + skills: DELETE.
- The model judge disagreed in places (T1 keep-root noul 0.87, T1 keep-overlay 0.60, T2 keep-overlay 0.86); arithmetic wins per the harness rule.
## Why this is interesting, and why it is weak
- T1-C1, with zero agent text, scored 92.2 - the best single run anywhere - implementing the full feature plus tests, docs and changelog.
- Nobody opened AGENTS.md in any run of either task. The fusion guide was opened in 7 of 9 T1 runs (including C runs); the annotation guide was never opened.
- Weaknesses that cut against the headline: n=2 in both A cells (two A-replicate agents produced empty diffs), within-condition spread exceeds every between-condition delta, and three 8-second no-op runs were scored on condition scaffolding. See METHOD.md.
## Contents
- METHOD.md - target, task selection log, adapters, protocol hashes, deviations.
- JUDGE-VS-PROBES.md - judge quality scores against objective probe outcomes, n=16.
- scorecard-T1.md, scorecard-T2.md - harness output, verbatim.
- per_diff_table.json - one row per judged diff.
