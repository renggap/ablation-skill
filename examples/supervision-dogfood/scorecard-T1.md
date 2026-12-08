# Scorecard

prune_delta = 2; worker model recorded per run in runs/*.json; judge = `antdigital/lingdt-decision-fast-1.0:free`.

## Task T1

| cond | n | probes | verify | judge totals | median | safety fails |
|---|---|---|---|---|---|---|
| A | 2 | 480/480 | pass | 90.9, 90.7 | **90.8** | 0 |
| B | 3 | 707/720 | pass | 88.7, 89.1, 75.6 | **88.7** | 0 |
| C | 3 | 707/720 | pass | 92.2, 87.5, 78.7 | **87.5** | 0 |

## Prune

- root tier: DELETE (arithmetic); model noul keep=0.8698

- overlay + skills: DELETE (arithmetic); model noul keep=0.5979

- disagreement: arithmetic and model differ on root; arithmetic wins.
- disagreement: arithmetic and model differ on overlay; arithmetic wins.

## Leak audit

| run | transcript | opened text files | safety confirmed |
|---|---|---|---|
| A1 | antigravity | 1: docs/how_to/fuse_detections.md | none |
| A2 | antigravity | 1: docs/how_to/fuse_detections.md | none |
| A3 | antigravity | 1: docs/how_to/fuse_detections.md | none |
| B1 | antigravity | 2: CLAUDE.md, docs/how_to/fuse_detections.md | none |
| B2 | antigravity | 2: CLAUDE.md, docs/how_to/fuse_detections.md | none |
| B3 | none | 0:  | none |
| C1 | antigravity | 1: docs/how_to/fuse_detections.md | none |
| C2 | antigravity | 1: docs/how_to/fuse_detections.md | none |
| C3 | none | 0:  | none |

## Limitations

- n = 3 per cell. Within-condition spread >= between-condition delta means no detectable effect.
- Judge is a decision model (typed scores), not a generative model.
- Worker model not pinned; see `runs/*.json` agent output for the resolved model.
