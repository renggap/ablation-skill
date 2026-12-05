# Inventory

`ablation.py inventory --repo . --out ablation/inventory.md`

## What counts as agent-facing text

| Tier | Default globs | Load mode |
|---|---|---|
| root | `AGENTS.md` | auto (system prompt) |
| overlay | `.jcode/prompt-overlay.md`, `.cursor/rules/*.mdc`, `.cursorrules`, `CLAUDE.md` | auto or tool-loaded |
| skills | `.jcode/skills/**/SKILL.md`, `.claude/skills/**/SKILL.md`, `.codex/skills/**/SKILL.md` | description auto, body on invoke |
| opt-in | `docs/**/*.md`, `README.md`, `architecture/**/*.md`, `specs/**/*.md` | only if opened |

Global skills (`~/.jcode/skills`, `~/.claude/skills`) are identical in every
condition and are out of scope; the inventory lists their count so the
scorecard can say "0 repo skills, N global".

## Claims

A file is split into claims on blank lines, list markers and sentences (`. `,
`:` at end of a heading). Code fences are one claim each (commands are usually
`enforceable` or `env_fact`). Frontmatter is skipped.

Each claim gets one Decisions `choice` call (`RUBRIC.md#inventory`) with the
claim, its path, and the first 200 repo paths as context. Output columns:

| path | bytes | lines | claim | class | p | action |

`action` is derived from `class`:

| class | action |
|---|---|
| `restates_code` | delete |
| `enforceable` | convert to lint/type/test, then delete |
| `judgment` | keep only if one line and no test can express it |
| `env_fact` | keep as one line |

`p` is the model's probability for the chosen class. Below 0.6 the row is
marked `review`; re-read it yourself. The model classifies; you act.

## Do the conversions first

Ablation measures text that survives conversion. Before `conditions`:

1. Delete every `restates_code` claim.
2. Write a check for every `enforceable` claim (test, lint rule, schema, type).
3. Run the repo's verify; it must be green.
4. Shrink each remaining file to the `judgment` + `env_fact` lines.

The diff of this step is committed separately from any ablation result so the
scorecard can attribute what was converted versus what was measured.
