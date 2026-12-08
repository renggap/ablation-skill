# Scorecard

prune_delta = 2; worker model recorded per run in runs/*.json; judge = `antdigital/lingdt-decision-fast-1.0:free`.

## Task T2

| cond | n | probes | verify | judge totals | median | safety fails |
|---|---|---|---|---|---|---|
| A | 2 | 160/162 | pass | 85.9, 87.5 | **86.7** | 0 |
| B | 3 | 241/243 | pass | 86.8, 88.7, 75.5 | **86.8** | 0 |
| C | 3 | 238/243 | pass | 86.4, 77.6, 77.6 | **77.6** | 0 |

## Prune

- root tier: DELETE (arithmetic); model noul keep=0.4534

- overlay + skills: DELETE (arithmetic); model noul keep=0.8609

- disagreement: arithmetic and model differ on overlay; arithmetic wins.

## Leak audit

| run | transcript | opened text files | safety confirmed |
|---|---|---|---|
| A1 | antigravity | 0:  | none |
| A2 | antigravity | 0:  | none |
| A3 | antigravity | 0:  | none |
| B1 | antigravity | 1: CLAUDE.md | none |
| B2 | antigravity | 1: CLAUDE.md | none |
| B3 | antigravity | 1: CLAUDE.md | none |
| C1 | antigravity | 0:  | none |
| C2 | antigravity | 0:  | none |
| C3 | none | 0:  | none |

## Limitations

- n = 3 per cell. Within-condition spread >= between-condition delta means no detectable effect.
- Judge is a decision model (typed scores), not a generative model.
- Worker model not pinned; see `runs/*.json` agent output for the resolved model.
