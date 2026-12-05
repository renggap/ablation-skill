---
name: ablation-skill
description: >
  Audit every unstructured agent-facing text in a repo (AGENTS.md, CLAUDE.md,
  cursor rules, SKILL.md files, architecture/spec markdown) and replace as much
  as possible with executable checks (lints, types, tests). Then prove
  empirically which remaining text earns its context window with a blinded
  A/B/C ablation: fresh worktrees per run, pre-registered prune rule,
  transcript leak audit, and an OpenRouter Decisions (System One) judge.
  Use when the user says "ablation", "does this AGENTS.md help", "prune agent
  instructions", "context budget", "is this skill worth it", "skill bloat",
  or asks to inventory agent instructions.
license: MIT
compatibility: Requires python3.9+, git, a coding-agent CLI runnable headless (default `jcode run`), and an OpenRouter API key (env OPENROUTER_API_KEY or ~/.config/jcode/openrouter.env).
metadata:
  version: "1.0.0"
  author: renggap
allowed-tools: Bash(python3:*) Bash(git:*) Bash(gh:*) Bash(wc:*) Bash(grep:*)
---

# ablation-skill

Agent instructions are a hypothesis. Treat them like one: inventory, enforce
mechanically, then measure. Text that cannot beat a smaller text set under a
pre-registered rule gets deleted; recurring failures become tests, not prose.

Everything below is a command. The reasoning lives in `references/` and loads
only when a step needs it.

## 0. Decide with System One, not prose

Every judgment in this skill goes through `scripts/decide.py`, a thin client for
the OpenRouter Decisions API (`POST /api/alpha/decisions`, typed `noul` /
`choice` / `score` questions, calibrated probabilities, no generated text).

```bash
scripts/decide.py --state "..." --ask keep_large:noul:"Keep the larger text set?" \
                  --ask cls:choice:"Classify this claim" --criteria cls:restates_code,enforceable,judgment,env_fact
```

Use it for anything you would otherwise "decide" by reasoning: classifying a
claim, confirming a safety flag, scoring a diff, keep-or-delete. Fail closed:
a `refusal` or missing answer is an error, never a default.

## 1. Inventory

```bash
scripts/ablation.py inventory --repo . --out ablation/inventory.md
```

Lists every agent-facing file with bytes, lines and load mode (auto-loaded vs
opt-in). Splits each file into claims and classifies each claim with a Decisions
`choice` question into: `restates_code` (delete), `enforceable` (convert to a
lint/type/test, then delete), `judgment` (keep only if concise), `env_fact`
(keep as one line). Review the table, fix misclasses, then act: delete and
convert before any ablation. See `references/INVENTORY.md`.

## 2. Write the adapter and the tasks

```bash
scripts/ablation.py init --repo .            # writes ablation.adapter.json + ablation/tasks/*.md
```

The adapter is repo-specific and lives in the repo, not in the skill. It names
the agent CLI, the three text tiers (root / overlay / skills), the opt-in docs,
the verify command and the transcript source. Tasks carry an objective rubric
and a probe script the agent is never told about. Schema and defaults:
`references/ADAPTER.md`.

## 3. Pre-register, then run

```bash
scripts/ablation.py conditions --repo .       # A full, B overlay+skills, C none
scripts/ablation.py run --repo . --task T1 --replicates 3
scripts/ablation.py audit --repo .            # leak audit from real transcripts
scripts/ablation.py judge --repo .            # Decisions judge on blinded diffs
scripts/ablation.py report --repo .           # scorecard.md, leaks.md, prune.md
```

Conditions differ ONLY in the text under test; the harness asserts that with
`git diff --stat` before every run and aborts otherwise. Each replicate is a
fresh worktree, interleaved A1,B1,C1,A2,... so provider drift hits all
conditions equally. Diffs are stripped of branch names, SHAs and notes before
the judge sees them. The prune rule and its thresholds are written to
`ablation/protocol.md` by `init` and must not change after the first run.
Full protocol: `references/PROTOCOL.md`. Rubric questions: `references/RUBRIC.md`.

## 4. Apply the rule, then stop

`report` prints the verdict per text tier (keep / delete / convert) and the
per-run leak table: which docs were opened, which sat unread in the prompt,
where extra text helped or hurt. Delete what fails. Convert every recurring
failure mode into a test or lint. Do not add prose back for a failure a test
can catch. If the judge's answer and your intuition disagree, the judge wins;
if the judge refused, nothing is decided.

## Edge cases

- No OpenRouter key: `decide.py` exits 2 before any API call. Do not fall back to a chat model or to guessing.
- Agent CLI cannot run headless: set `"agent_cli": null` in the adapter; `run` then only prepares worktrees and diffs, and you launch each replicate yourself using the printed command.
- Transcripts unavailable (provider not in `references/ADAPTER.md#transcript-sources`): `audit` reports `transcript_source: none` and the leak column stays `unknown`. Say so in the scorecard; never infer opens from the diff alone.
- Repo with no tests and no verify command: the ablation still runs, but `verify_cmd` is empty and the scorecard carries `verify: none`. That is a finding, not a blocker.
- Fewer than 3 replicates per cell: `report` refuses to emit a verdict (`n<3`).

## Self-test

```bash
scripts/decide.py --selftest      # 4-case matrix: clean / secret / no-auth delete / authed route
scripts/ablation.py selftest      # audit on bundled synthetic transcripts
```
