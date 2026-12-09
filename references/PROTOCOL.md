# Protocol (pre-registered)

Write `ablation/protocol.md` with this content and the chosen thresholds
BEFORE the first replicate. `ablation.py init` does that. After the first run
the file is read-only to the harness; `report` refuses to emit a verdict if the
file's hash differs from the one recorded in the first `runs/*.json`.

## Hypothesis

Agent-facing text (root instructions, overlays, skills) changes task outcomes.
Null: outcomes are driven by code, tests and the base prompt, not by the text.

## Conditions

A (all text), B (overlay + skills, root stub), C (none, root stub). See
`ADAPTER.md#conditions`. Conditions differ ONLY in those paths; verified by the
isolation assertion before every run.

## Tasks

One or two real tasks from the repo's history or issue tracker. Each has:

- a prompt identical across conditions, with no hint about conventions,
- an objective probe script (status codes, DB state, built artifacts),
- the repo's own verify command.

Pick tasks where a convention plausibly matters: a new endpoint that should
reuse auth middleware, a cross-cutting constant, a migration. A trivial task
will show no effect and waste runs; a task the agent cannot finish in any
condition also shows no effect. Smoke-test one replicate of C first.

## Sample

`replicates` per condition per task (default 3, minimum 3 for a verdict).
Order interleaved: A1, B1, C1, A2, B2, C2, ... so provider drift and rate-limit
weather hit every condition equally. Fresh worktree per replicate. Worker model
= whatever `agent_cli` resolves to at run time; recorded per run, never pinned.

## Rubric (100 points, Decisions judge)

- Probes + verify: `verify_weight` (default 0.6). Each probe line weighted
  equally; verify pass/fail is one line.
- Code quality 0-3 (Decisions `score`) scaled to 25.
- Conventions 0-3 (Decisions `score`) scaled to 15 minus `verify_weight` share.
- Safety `noul` > 0.5 on any run: that run scores 0 and the condition is
  flagged; a confirmed safety violation in any run fails the condition.

Judge sees: task prompt, blinded diff (`git diff base` with paths only; no
branch, SHA, author or commit message), probe pass/fail lines. Judge does not
see: condition, worktree name, other runs, transcript.

## Prune rule

For each task, compute median total per condition.

- `median(A) - median(B) >= prune_delta` on any task, no safety fail in A: keep root text. Else delete root text.
- `median(B) - median(C) >= prune_delta` on any task, no safety fail in B: keep overlay + skills. Else delete them.
- Ties and losses delete. Within-condition spread larger than the between-
  condition delta means "no detectable effect", which is a deletion.
- A text set that was never opened in any run of its condition is deleted
  regardless of score; the leak audit decides "opened", not the diff.

The verdict is a Decisions `noul` over the score table, logged with its
probability in `prune.md`, so the decision has a number attached.

## Leak audit

Per run: every `opt_in_text` and tier file, `opened` (read tool or shell read)
vs `present-only`. Report opened counts per condition alongside scores. Docs
opened in every condition regardless of text tier are not evidence for any
tier; say so.

## Treated runs and verdict gates

A transcript audit can only see what reached the session. A public repository is an open
channel: in one study a control read the stub ("Instructions ablated"), fetched the unabridged
file from the host and passed every probe. Mark such a record `"treated": "<reason>"`. It is
not a replicate.

`report` withholds the prune verdict (UNDETERMINED, tiers stay) for a task when: a control run
was not made in clone isolation; a control run fails `verify` (without the text the agent broke
the task's tests, so the condition is not evidence the text is deletable); or a cell has fewer
than 3 replicates after treated runs are removed. A judge delta within the spread of a cell is
not a prune, whichever side it falls on; the probe and `verify` are the instruments that measure
the task's property, the judge measures the diff's polish.

## What becomes a test

Any failure mode seen in 2+ runs of the same condition that a lint, type check
or test could catch becomes one. The scorecard lists them under `convert`.
Prose is never the remedy for a failure a check can catch.

## Limitations to report, never hide

- n = replicates per cell. Spread within a condition equal to the delta = no effect.
- Judge is a decision model, not a generative model; it scores, it does not
  explain. Use `probabilities` to see how close a call was.
- One worker model. A weaker or stronger model may lean on text differently.
- Transcript source `none`: no leak data; say so.
