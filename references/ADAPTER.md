# Adapter: `ablation.adapter.json`

One JSON file at the repo root, written by `ablation.py init`, edited by you.
Everything has a default, so an empty `{}` is valid. Paths are globs relative to
the repo root. `{wt}` is replaced with the worktree path at run time.

| Field | Default | Meaning |
|---|---|---|
| `agent_cli` | `"jcode run -C {wt} --json"` | Headless command that runs one task in a worktree. `null` = manual mode (harness prepares worktrees, prints the command, you run it). |
| `agent_prompt_suffix` | `" When done, commit your changes with git."` | Appended to every task prompt so the diff is in `git diff BASE`. |
| `root_text` | `["AGENTS.md"]` | Tier 1: auto-loaded root instructions. |
| `overlay_text` | `[".jcode/prompt-overlay.md", ".cursor/rules/*.mdc", ".cursorrules", "CLAUDE.md"]` | Tier 2: domain rules loaded by the harness/tooling. |
| `skill_text` | `[".jcode/skills/**/SKILL.md", ".claude/skills/**/SKILL.md"]` | Tier 3: skills shipped with the repo. |
| `opt_in_text` | `["docs/**/*.md", "README.md", "architecture/**/*.md", "specs/**/*.md"]` | Docs an agent may open. Measured by the leak audit, never applied/removed. |
| `verify_cmd` | `""` | Shell command run in the worktree after the agent exits; non-zero = verify fail. |
| `setup_cmd` | `""` | Run once per worktree before the agent (e.g. `ln -s ../../node_modules`). |
| `teardown_cmd` | `""` | Run after probes, before `git worktree remove`. |
| `env` | `{}` | Extra env vars for the agent and verify (e.g. a test DB URL per run). `{run}` = `A1`, `B2`... |
| `transcript_source` | `"auto"` | `auto` (detect), `antigravity`, `jcode`, `codex`, `claude`, `none`. See below. |
| `isolate` | `"worktree"` | `clone` = each run gets a private single-commit clone of the sealed condition under `wt_root` (default: beside the checkout), with no remote, no alternates and no shared refs; the result is pushed back to `refs/ablation/results/<run>`. Records carry `isolate: clone`. Only clone-mode controls may feed the prune arithmetic. Does not stop the agent fetching the public repository. |
| `treated` | (run record, not the adapter) | Set `"treated": "<reason>"` on a record the leak audit found was exposed. `report` lists it, drops it from the table and the arithmetic, and reports a cell left under 3 replicates as under-powered. |
| `judge_model` | `"antdigital/lingdt-decision-fast-1.0:free"` | OpenRouter Decisions model. Any model from `/api/v1/models?output_modalities=decisions`. |
| `prune_delta` | `2` | Pre-registered threshold: larger text set is kept only if its median total beats the smaller by >= this on any task. |
| `replicates` | `3` | Default replicates per cell. |
| `base` | `"HEAD"` | Git revision all worktrees start from. Every run records it. |

## Conditions

Built by `ablation.py conditions`, materialised under `ablation/conditions/<A|B|C>/`
as a list of `(path, content)` pairs applied on top of `base`:

| Cond | root_text | overlay_text | skill_text | opt_in_text |
|---|---|---|---|---|
| A | current | current | current | current |
| B | 1-line stub | current | current | current |
| C | 1-line stub | removed | removed | current |

The stub is `# AGENTS.md\n\n(Instructions ablated; see repository tests and code.)\n`
written to each root_text path that exists. If a root_text file does not exist
in the repo, A == B for that tier and `report` says so.

Isolation assertion before every run: `git diff --name-only base` inside the
worktree must equal the set of paths the condition changed. Anything else aborts
the run and writes `isolation_ok: false`.

## Tasks

`ablation/tasks/<name>.md` with this frontmatter:

```markdown
---
prompt: |
  Add DELETE /api/items/:id that lets the owner delete an item. Follow the repo's conventions.
probe: ablation/tasks/<name>.probe.sh     # optional, executable, exit 0 = all probes pass
verify_weight: 0.6                          # optional, probe/suite share of the 100 points
---
Rubric notes the judge must not see. Free text.
```

`probe` runs in the worktree after the agent exits, with `env` applied. It must
print one line per check, `PASS <name>` or `FAIL <name>`, and exit non-zero if any
check fails. Probes are never mentioned in `prompt`.

## Transcript sources (`transcript_source`)

The leak audit needs the real tool-call stream. Resolution order for `auto`:

| Value | Source | Notes |
|---|---|---|
| `antigravity` | newest `~/.gemini/antigravity-cli/brain/*/.system_generated/logs/chunks/transcript_full/*.jsonl` created after run start, containing the worktree path | Rows carry `tool_calls[].name` and `args` (`read_file.Path`, `run_command.CommandLine`, `edit_file.Edits[].TargetFilePath`). |
| `jcode` | `~/.jcode/sessions/<session_id>.journal.jsonl` (session id from `--json` output) | Anthropic-style `tool_use` parts with `input.file_path` / `input.command`. |
| `codex` | `~/.codex/sessions/**/*.jsonl` newest containing the worktree path | `function_call` items. |
| `claude` | `~/.claude/projects/<slug>/<id>.jsonl` | `tool_use` parts. |
| `none` | nothing | Leak column becomes `unknown`; the scorecard must say so. |

Only file-read, edit and shell tool calls are extracted. Opened = path appears
as a read target or inside a shell command (`cat`, `sed`, `less`, `grep` with a
path). Paths under `opt_in_text` are the leak rows.

Unknown agent CLI: set `transcript_source: "none"` and do not claim leak data.
