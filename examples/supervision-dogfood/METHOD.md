# Method (what was actually done)
## Target
roboflow/supervision, develop branch. Two campaigns in separate clones under /home/dogfood.
- T1 base 5142c156f390f30b7fa23fc306d55645d89c872d (parent of PR 3157 merge eae0d16458977e6d01893eb4491b1296a44516ae).
- T2 base e0d4019989d030c5b2c557bccb020565330674e3 (parent of PR 3156 merge 5142c156f390f30b7fa23fc306d55645d89c872d).
Picked because: real AGENTS.md (12.6k chars), conventions that probes can see (config constants, type hints, vectorization, Detections patterns), mature tests mirroring src.
## Task selection log (rule: two most recent merged PRs that add a numpy-only helper with tests and no heavy deps)
- 3163 ci pins: rejected, no feature. 3162 dep bump: rejected, no feature.
- 3160 draw/zone/video fix: rejected, touches cv2/video/av/io (heavy).
- 3159 detection audit fix: rejected, touches inference/vlm/geotiff (heavy).
- 3158 deps cap: rejected, no feature.
- 3157 feat fusion groups: ACCEPTED as T1 (core.py +170/-17, tests +79/-6).
- 3156 legacy OBB parsing: ACCEPTED as T2 (native_obb.py +38, tests +42/-0, adapters 1-line, all numpy/PIL/vendored-cv2).
- 3155 WBF perf and 3149 can_seed: qualify but older than the picks; held as spares.
Task base = first parent of the PR merge commit (linear history, verified).
## Adapter (identical except base, verify_cmd, opt_in)
- agent_cli: jcode run -C {wt} --json {prompt}. The harness default omits {prompt}, which sends the agent no task; fixed before any run.
- root_text [AGENTS.md]; overlay [CLAUDE.md, .github/copilot-instructions.md]; skill [.github/skills/**/SKILL.md]; opt_in task guide + README.md.
- opt_in was narrowed from docs/** to one how-to guide per task after the full-docs inventory proved infeasible (67 files, ~950 sentence-level claims, one Decisions call each, free-tier crawl). Tiers under test were never narrowed.
- transcript_source auto (jcode journal path does not exist in jcode v1.4.0; real transcripts are Antigravity brain chunks).
- verify_cmd: venv pytest on the feature test files. probe: merge-commit version of the same test files, copied over the worktree copies, run, then restored. Probe FAILS at base (T1: 13 failed/226 passed; T2: 2 failed/78 passed) and is green at merge (T1: 239/239 implied by C1 240/240 with verify; T2: 80/80 verified in a scratch worktree).
- Frozen protocols: T1 f5df1b20..., T2 dbcee5b1.... prune_delta 2, replicates 3, judge antdigital/lingdt-decision-fast-1.0:free.
## Worker and environment
- jcode v1.4.0 headless, defaults (one run stdout: provider Antigravity, model default). Unpinned by design; per-run records kept.
- One shared venv (numpy/scipy/pytest/pillow/opencv-headless), symlinked by absolute path in verify/probe; base test files green before any run (412 passed).
- 18 runs, 6552 agent-seconds total (~109 min, parallel campaigns). jcode reports zero token usage, so cost is time only.
## Deviations found during the work (all pre-full-run)
1. Protocol files first recorded base HEAD (init ran before adapters were placed); repinned to true SHAs, hashes recorded after.
2. Harness transcript finder read only the first matching chunk and never matched jcode sessions; patched to merge all matching candidates and dedupe. adapters set to auto.
3. Free Decisions model rejects states above ~55-60k chars (502, deterministic). All 16 judgements use compact probe summaries (counts + FAIL lines) with state capped at 50000 chars; three early full-format scores were replaced for comparability.
4. Decisions daily quota was hit mid-study (429); judging waited for reset. Key file had been rotated to .bak meanwhile; restored from the user-owned backup.
5. inventories ran with --no-api (474 claims each, structure only) after the API-classified attempt proved infeasible.
## Reliability findings (not verdicts)
- 2 of 18 runs produced empty diffs (both A3): agents worked (one for 169s with transcript) but changed nothing.
- 3 of 18 runs were ~8s no-ops with no transcript (T1-B3, T1-C3, T2-C3); their condition-scaffolding diffs were still judged (lowest score in each cell, medians unaffected).
- Both A cells ended n=2, so the harness n>=3 gate forced arithmetic DELETE regardless of deltas; medians over n=2 are fragile.
- Within-condition spread (up to 13.5) exceeds every between-condition delta: by the protocol own limitation clause this is no detectable effect, stated alongside the DELETE verdicts.
