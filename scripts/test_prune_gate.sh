#!/usr/bin/env bash
# Regression test for the prune verdict gate: a task whose B/C runs were not made in isolation mode
# "clone" must never produce DELETE (a stub the worker could read back yields A == B by
# construction). With clone-stamped records the arithmetic must still run.
# Needs judged run records with a real judge model key (calls the free judge once per branch).
# Usage: scripts/test_prune_gate.sh <repo with ablation/runs/*.json judged>   (exit 0 = pass)
set -euo pipefail
H="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:?repo with judged ablation/runs}"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail=0
chk() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
for mode in clone worktree; do
  R="$T/$mode"; mkdir -p "$R/ablation/runs" "$R/ablation/out"
  cp "$SRC/ablation.adapter.json" "$R/" 2>/dev/null || true
  cp "$SRC/ablation/out/audit.json" "$R/ablation/out/" 2>/dev/null || echo "[]" > "$R/ablation/out/audit.json"
  python3 - "$SRC" "$R" "$mode" <<'PY'
import json, sys, shutil
from pathlib import Path
src, dst, mode = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
for p in (src / "ablation" / "runs").glob("*.json"):
    r = json.loads(p.read_text())
    if r.get("judge") and r["cond"] in "BC":
        r["isolate"] = mode
    (dst / "ablation" / "runs" / p.name).write_text(json.dumps(r))
PY
  out="$(python3 "$H/scripts/ablation.py" --repo "$R" report 2>&1 || true)"
  prune="$(printf '%s\n' "$out" | sed -n '/^## Prune/,/^## Leak audit/p')"
  case "$mode" in
    clone)    chk "clone-stamped control runs: arithmetic verdict printed"   "printf '%s\n' \"\$prune\" | grep -q 'root tier: \(KEEP\|DELETE\) (arithmetic)'" ;;
    worktree) chk "non-isolated control runs: UNDETERMINED, no verdict"       "printf '%s\n' \"\$prune\" | grep -q 'UNDETERMINED' && ! printf '%s\n' \"\$prune\" | grep -q 'root tier: \(KEEP\|DELETE\) (arithmetic)'" ;;
  esac
done
exit $fail
