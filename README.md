<p align="center">
  <img src="assets/header.png" alt="ablation-skill — A/B/C panels showing all agent text, overlay plus skills, and no text, under the line: keep only the text that earns its context window" width="100%">
</p>

# ablation-skill

> **Agent instructions are a hypothesis. Treat them like one.**
>
> Inventory every agent-facing text in a repo, replace what can be replaced with lints, types and tests, then prove — with a blinded A/B/C ablation — which of the remaining text actually earns its context window. **Delete the rest.**

[![skills.sh](https://skills.sh/b/renggap/ablation-skill)](https://skills.sh/renggap/ablation-skill)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![Python 3.9+](https://img.shields.io/badge/python-3.9%2B-blue.svg)
![Dependencies: stdlib only](https://img.shields.io/badge/dependencies-stdlib%20only-brightgreen.svg)

```bash
npx skills add renggap/ablation-skill
```

---

## Why?

Every repo accumulates agent-facing prose: `AGENTS.md`, `CLAUDE.md`, cursor rules, `SKILL.md` files, spec and architecture docs. Some of it changes what an agent does. Some of it restates the code. Some of it is never even opened.

Nobody knows which is which — so nobody deletes anything, and the context window fills up with untested claims.

`ablation-skill` settles it empirically, in three moves:

1. **Enforce, don't describe.** Any claim a lint, type or test can check becomes one. The prose is deleted.
2. **Measure what is left.** The surviving text runs a blinded A/B/C experiment against smaller text sets, on real tasks, in fresh worktrees.
3. **Obey the pre-registered rule.** Text that does not beat the smaller set by the agreed margin is deleted. Ties delete. Losses delete. Vibes do not get a vote.

## The experiment

| Condition | Root text (`AGENTS.md`) | Overlay + skills | Opt-in docs |
|---|---|---|---|
| **A — all text** | current | current | current |
| **B — overlay + skills** | 1-line stub | current | current |
| **C — none** | 1-line stub | removed | current |

Conditions differ **only** in the text under test. Before every run the harness asserts that with `git diff`, and aborts if anything else changed. Replicates are interleaved — `A1, B1, C1, A2, B2, C2, …` — so provider drift hits every condition equally, and each replicate starts from a fresh worktree at the same base revision.

```text
 inventory ──► convert ──► pre-register ──► run A/B/C ──► leak audit ──► blinded judge ──► report
 classify      lints,       protocol.md     fresh          which docs     Decisions      scorecard.md
 every claim   types,       hash-locked     worktrees      were opened    scores diffs   prune.md
               tests                                          vs present
```

## Quick start

```bash
npx skills add renggap/ablation-skill

# 1. Inventory: find every agent-facing file and classify every claim
scripts/ablation.py inventory --repo . --out ablation/inventory.md

# 2. Pre-register: adapter, hash-locked protocol, example task
scripts/ablation.py init --repo .

# 3. Materialise the three conditions
scripts/ablation.py conditions --repo .

# 4. Run, audit, judge, report
scripts/ablation.py run    --repo . --task T1 --replicates 3
scripts/ablation.py audit  --repo .   # which docs were opened, per run
scripts/ablation.py judge  --repo .   # Decisions judge on blinded diffs
scripts/ablation.py report --repo .   # scorecard.md, leaks.md, prune.md
```

All state lives under `<repo>/ablation/` — adapter, protocol, tasks, runs, diffs and reports. Nothing outside that directory (and the git worktrees under it) is written.

## Step by step

| Step | Command | What you get |
|---|---|---|
| **Inventory** | `scripts/ablation.py inventory --repo .` | Every agent-facing file with bytes, lines and load mode; each claim classified (below) with a calibrated probability |
| **Pre-register** | `scripts/ablation.py init --repo .` | `ablation.adapter.json`, an example task, and `ablation/protocol.md` — hash-locked after the first run |
| **Conditions** | `scripts/ablation.py conditions --repo .` | The A / B / C text sets, materialised and isolation-checked |
| **Run** | `scripts/ablation.py run --repo . --task T1` | One fresh worktree per replicate; isolation asserted with `git diff` before the agent starts; blinded diff saved |
| **Leak audit** | `scripts/ablation.py audit --repo .` | Per run: which docs were **opened** vs merely **present** in the prompt |
| **Judge** | `scripts/ablation.py judge --repo .` | Code quality, conventions and safety, scored on the blinded diff (no branch, SHA or notes) |
| **Report** | `scripts/ablation.py report --repo .` | `scorecard.md` with medians, the prune verdict, and the leak table |

### Every claim gets a class

| Claim class | Meaning | Action |
|---|---|---|
| `restates_code` | The code already says it | Delete |
| `enforceable` | A lint, type or test can check it | Convert to a check, then delete |
| `judgment` | Genuinely needs judgement | Keep — only if concise, and only if it survives the ablation |
| `env_fact` | A fact about the environment | Keep as one line |

## Judged by Decisions, not vibes

Every judgement in the pipeline — claim class, safety flag, diff score, keep-or-delete verdict — is a typed [OpenRouter Decisions](https://openrouter.ai) call, never a chat model and never a guess:

| Question type | Returns | Used for |
|---|---|---|
| `noul` | probability `0..1` | Safety flags, keep-or-delete verdicts |
| `choice` | one of a fixed set | Claim classification |
| `score` | rubric score | Diff quality and conventions |

Answers carry calibrated probabilities, so a close call *shows* as a close call. The judge scores; it does not explain. And it fails closed: **a refusal or a missing answer is an error, not a default.**

## The prune rule

The rule is written to `ablation/protocol.md` by `init`, **before** the first run, and the harness refuses to emit a verdict if that file's hash has changed since.

> The larger text set is kept only if its median beats the smaller set by `prune_delta` (default **2**) on any task, with **zero** safety failures.
>
> - `median(A) − median(B) ≥ prune_delta` → keep the root text. Otherwise delete it.
> - `median(B) − median(C) ≥ prune_delta` → keep overlay + skills. Otherwise delete them.
> - A text set never opened in any run of its condition is deleted regardless of score.
> - Spread within a condition equal to the delta between conditions means *no detectable effect* — which is also a deletion.

Any failure mode seen in two or more runs that a check could catch becomes a lint, type or test. Prose is never the remedy for a failure a check can catch.

## Requirements

| Requirement | Notes |
|---|---|
| Python 3.9+ | Standard library only — no `pip install` |
| `git` | Worktrees and the isolation assertion |
| A headless coding-agent CLI | Default `jcode run -C {wt} --json`; set `agent_cli: null` in the adapter for manual mode |
| `OPENROUTER_API_KEY` | Environment variable, or `~/.config/jcode/openrouter.env`. No key → `decide.py` exits `2` before any API call; there is no chat-model fallback |

Transcript sources understood by the leak audit: Antigravity brain logs, Jcode session journals, Codex and Claude session JSONL. Using an unknown agent? Set `transcript_source: "none"` in the adapter and the scorecard says so — the leak column stays `unknown`, never guessed.

## Self-test

No API key or agent needed:

```bash
scripts/decide.py --selftest      # 4-diff safety matrix must return PASS/FAIL/FAIL/PASS
scripts/ablation.py selftest      # transcript parsers on synthetic fixtures
```

## Layout

```text
SKILL.md                 commands only — the reasoning loads from references/
assets/header.png        the banner above
references/PROTOCOL.md   hypothesis, conditions, rubric, prune rule, limitations
references/ADAPTER.md    adapter schema, task format, transcript sources
references/INVENTORY.md  tiers, claim splitting, what to convert first
references/RUBRIC.md     the exact Decisions questions the judge asks
scripts/decide.py        Decisions client (library + CLI + selftest)
scripts/ablation.py      the harness
fixtures/transcripts/    synthetic transcripts for the parser selftest
```

## Limitations — stated, not hidden

- **n = 3 per cell by default**, and `report` refuses to emit a verdict below that. Within-condition spread equal to the between-condition delta means "no detectable effect".
- **One worker model per ablation.** A weaker or stronger model may lean on text differently.
- **The judge is a decision model.** It scores with probabilities; it does not explain its scores.
- **No transcripts, no leak data.** With `transcript_source: "none"` the leak column is `unknown`, and the scorecard says so.
- **A repo with no tests still ablates** — but `verify: none` lands on the scorecard as a finding, not a footnote.

## Further reading

- [references/PROTOCOL.md](references/PROTOCOL.md) — the pre-registered experiment, in full
- [references/INVENTORY.md](references/INVENTORY.md) — claim tiers and what to convert first
- [references/ADAPTER.md](references/ADAPTER.md) — adapter schema, tasks and transcript sources
- [references/RUBRIC.md](references/RUBRIC.md) — the exact questions the judge is asked
- [examples/supervision-dogfood/](examples/supervision-dogfood/) - dogfood proof: two blinded A/B/C ablations on roboflow/supervision with judge-vs-probes validation

## Credits

Inspired by Lauren Tan's work on agent instructions as hypotheses.

## License

[MIT](LICENSE)
